use super::{SqliteCatalog, database_error, gallery, sqlite_integer};
use crate::domain::{
    GalleryCollection, GalleryDuplicateMode, GalleryQuery, GallerySortDirection, GallerySortKey,
    ScanError,
    gallery_groups::GalleryGroupFilter,
    gallery_metadata_filter::GalleryMetadataFilter,
    rule_album::{RuleAlbum, RuleAlbumCriteria, RuleAlbumKey, invalid, stale},
};
use crate::ports::rule_album::RuleAlbums;
use rusqlite::{OptionalExtension, Row, params};

const PAGE_SIZE: i64 = 32;

// Only durable inputs belong here. A result manifest would freeze search membership.
#[derive(serde::Serialize, serde::Deserialize)]
#[serde(deny_unknown_fields)]
struct SavedCriteria {
    collection: GalleryCollection,
    root_id: Option<String>,
    folder_relative_path: Option<String>,
    include_descendants: bool,
    search_text: String,
    description: Option<String>,
    metadata_filter: GalleryMetadataFilter,
    sort_key: GallerySortKey,
    sort_direction: GallerySortDirection,
    duplicate_mode: GalleryDuplicateMode,
    group_filter: GalleryGroupFilter,
}

fn encode(criteria: &RuleAlbumCriteria) -> Result<String, ScanError> {
    criteria.validate()?;
    let query = &criteria.query;
    gallery::validate_gallery_query(query)?;
    let mut metadata_filter = query.metadata_filter.clone();
    metadata_filter.image_text_cursor = None;
    if let Some(place) = &mut metadata_filter.place {
        place.cursor = 0;
    }
    if let Some(quality) = &mut metadata_filter.quality {
        quality.cursor = 0;
    }
    let value = SavedCriteria {
        collection: query.collection.clone(),
        root_id: query.root_id.clone(),
        folder_relative_path: query.folder_relative_path.clone(),
        include_descendants: query.include_descendants,
        search_text: query.search_text.clone(),
        description: criteria.description.clone(),
        metadata_filter,
        sort_key: query.sort_key.clone(),
        sort_direction: query.sort_direction.clone(),
        duplicate_mode: query.duplicate_mode.clone(),
        group_filter: query.group_filter,
    };
    let text = serde_json::to_string(&value).map_err(|_| invalid())?;
    if text.len() > 131072 {
        return Err(invalid());
    }
    Ok(text)
}

fn decode(text: &str, cursor: u64) -> Result<RuleAlbumCriteria, ScanError> {
    if text.len() > 131072 {
        return Err(invalid());
    }
    let data: SavedCriteria = serde_json::from_str(text).map_err(|_| invalid())?;
    let mut filter = data.metadata_filter;
    filter.image_text_cursor = (!filter.image_text.is_empty()).then_some(cursor);
    if let Some(place) = &mut filter.place {
        place.cursor = cursor;
    }
    if let Some(quality) = &mut filter.quality {
        quality.cursor = cursor;
    }
    let query = GalleryQuery {
        collection: data.collection,
        root_id: data.root_id,
        folder_relative_path: data.folder_relative_path,
        include_descendants: data.include_descendants,
        search_text: data.search_text,
        metadata_filter: filter,
        sort_key: data.sort_key,
        sort_direction: data.sort_direction,
        duplicate_mode: data.duplicate_mode,
        group_filter: data.group_filter,
        ..Default::default()
    };
    gallery::validate_gallery_query(&query)?;
    let criteria = RuleAlbumCriteria {
        query,
        description: data.description,
    };
    criteria.validate()?;
    Ok(criteria)
}

fn stored_key(key: &RuleAlbumKey) -> Result<[i64; 2], ScanError> {
    Ok([
        sqlite_integer(key.id, "rule album")?,
        sqlite_integer(key.revision, "rule revision")?,
    ])
}

fn header(row: &Row<'_>) -> rusqlite::Result<RuleAlbum> {
    let positive = |index: usize| {
        let value: i64 = row.get(index)?;
        u64::try_from(value)
            .ok()
            .filter(|v| *v > 0)
            .ok_or(rusqlite::Error::IntegralValueOutOfRange(index, value))
    };
    Ok(RuleAlbum {
        key: RuleAlbumKey {
            id: positive(0)?,
            revision: positive(1)?,
        },
        name: row.get(2)?,
    })
}

impl RuleAlbums for SqliteCatalog {
    fn list(&self, before: Option<u64>) -> Result<Vec<RuleAlbum>, ScanError> {
        let cursor = before
            .map(|id| sqlite_integer(id, "rule album"))
            .transpose()?
            .unwrap_or(i64::MAX);
        self.connection
            .prepare_cached(
                "SELECT id,revision,name FROM rule_albums
            WHERE id<?1 ORDER BY id DESC LIMIT ?2",
            )
            .map_err(database_error)?
            .query_map(params![cursor, PAGE_SIZE], header)
            .map_err(database_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(database_error)
    }

    fn resolve(&self, key: &RuleAlbumKey) -> Result<RuleAlbumCriteria, ScanError> {
        let (text, cursor): (String, i64) = self
            .connection
            .query_row(
                "SELECT criteria, (SELECT COALESCE(MAX(id),0) FROM photo_observations)
             FROM rule_albums WHERE id=?1 AND revision=?2",
                stored_key(key)?,
                |r| Ok((r.get(0)?, r.get(1)?)),
            )
            .optional()
            .map_err(database_error)?
            .ok_or_else(stale)?;
        let criteria = decode(&text, super::sqlite_unsigned(cursor, "observation cursor")?)?;
        gallery::organization::validate_collection(&self.connection, &criteria.query)?;
        Ok(criteria)
    }

    fn save(
        &mut self,
        previous: Option<&RuleAlbumKey>,
        name: &str,
        criteria: &RuleAlbumCriteria,
    ) -> Result<RuleAlbum, ScanError> {
        let payload = encode(criteria)?;
        let key = name.to_lowercase();
        let previous = previous.map(stored_key).transpose()?;
        let tx = self.begin_user_interactive_write()?;
        gallery::organization::validate_collection(&tx, &criteria.query)?;
        let taken: bool = tx
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM rule_albums WHERE name_key=?1 AND id<>?2)",
                params![key, previous.map_or(0, |prior| prior[0])],
                |r| r.get(0),
            )
            .map_err(database_error)?;
        if taken {
            return Err(ScanError::new(
                "rule_album_name_taken",
                "A rule album already uses this name",
            ));
        }
        let result = match previous {
            None => tx
                .query_row(
                    "INSERT INTO rule_albums(revision,name,name_key,criteria)
                    VALUES(1,?1,?2,?3) RETURNING id,revision,name",
                    params![name, key, payload],
                    header,
                )
                .map_err(database_error)?,
            Some([id, revision]) => tx
                .query_row(
                    "UPDATE rule_albums SET name=?1,name_key=?2,
                       criteria=?3,revision=revision+1 WHERE id=?4 AND revision=?5
                       RETURNING id,revision,name",
                    params![name, key, payload, id, revision],
                    header,
                )
                .optional()
                .map_err(database_error)?
                .ok_or_else(stale)?,
        };
        tx.commit().map_err(database_error)?;
        Ok(result)
    }

    fn remove(&mut self, key: &RuleAlbumKey) -> Result<(), ScanError> {
        let tx = self.begin_user_interactive_write()?;
        let deleted = tx
            .execute(
                "DELETE FROM rule_albums WHERE id=?1 AND revision=?2",
                stored_key(key)?,
            )
            .map_err(database_error)?;
        if deleted != 1 {
            return Err(stale());
        }
        tx.commit().map_err(database_error)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use crate::adapters::sqlite_catalog::{
        organization::tests::fixture, tests::publish_gallery_fixture,
    };
    use crate::ports::CatalogRepository;

    #[test]
    fn retired_source_keeps_its_rule_removable_but_never_broadens_the_query() {
        use crate::ports::organization::OrganizationRepository;
        let (_dir, mut catalog) = fixture();
        let album = catalog
            .create_organization_album("create", 0, "Trip", Default::default())
            .unwrap();
        let criteria = RuleAlbumCriteria {
            query: GalleryQuery {
                collection: GalleryCollection::Album {
                    album_id: album.album_id.clone(),
                },
                ..Default::default()
            },
            description: None,
        };
        let rule = catalog.save(None, "Travel", &criteria).unwrap();
        assert_eq!(catalog.resolve(&rule.key).unwrap(), criteria);
        catalog
            .delete_organization_album(
                "remove",
                album.operation.organization_revision,
                &album.album_id,
            )
            .unwrap();
        assert!(catalog.resolve(&rule.key).is_err());
        assert!(catalog.save(None, "Stale", &criteria).is_err());
        catalog.remove(&rule.key).unwrap();
    }

    #[test]
    fn rule_album_requeries_the_same_scope_and_protects_newer_edits() {
        let (_dir, mut catalog) = fixture();
        let criteria = RuleAlbumCriteria {
            query: GalleryQuery {
                root_id: Some("root-a".into()),
                ..Default::default()
            },
            description: None,
        };
        let first = catalog.save(None, "Morning", &criteria).unwrap();
        assert!(catalog.save(None, "morning", &criteria).is_err());
        let read = |catalog: &mut SqliteCatalog| {
            let query = catalog.resolve(&first.key).unwrap().query;
            catalog
                .load_snapshot(10, &query, "rules", None, None, None)
                .unwrap()
                .assets
                .into_iter()
                .map(|a| a.source.location_id)
                .collect::<Vec<_>>()
        };
        assert_eq!(read(&mut catalog).len(), 2);
        publish_gallery_fixture(
            &mut catalog,
            "scan-refresh",
            "root-a",
            r"C:\Fixture",
            &[("d", None, 5)],
        );
        assert_eq!(read(&mut catalog), ["d"]);
        let mut updated = criteria;
        updated.description = Some("春の花".to_string());
        updated.query.metadata_filter.image_text = "poster".to_string();
        updated.query.metadata_filter.image_text_cursor = Some(99);
        let current = catalog.save(Some(&first.key), "Garden", &updated).unwrap();
        assert_eq!(
            catalog.list(None).unwrap().as_slice(),
            std::slice::from_ref(&current)
        );
        assert!(catalog.list(Some(current.key.id)).unwrap().is_empty());
        assert!(catalog.save(Some(&first.key), "Evening", &updated).is_err());
        assert!(catalog.remove(&first.key).is_err());
        updated.query.metadata_filter.image_text_cursor = Some(0);
        assert_eq!(catalog.resolve(&current.key).unwrap(), updated);
        updated.query.search_text = "unrelated".into();
        assert!(catalog.save(None, "Ambiguous", &updated).is_err());
        catalog.remove(&current.key).unwrap();
        assert!(catalog.resolve(&current.key).is_err());
        assert_eq!(
            catalog
                .load_snapshot(10, &GalleryQuery::default(), "all", None, None, None)
                .unwrap()
                .assets
                .len(),
            2
        );
    }
}
