mod signatures;
#[cfg(test)]
mod tests;

use super::super::sqlite_unsigned;

use super::{SqliteCatalog, database_error, invalid, sqlite_integer};
use crate::domain::ScanError;
use crate::domain::photo_index::PhotoIndexKind;
use crate::domain::photo_people::{
    FaceEvidence, PhotoPeoplePage, PhotoPerson, Reference, validate_name,
};
use crate::ports::CatalogRepository;
use crate::ports::photo_index::PeopleStore;
use rusqlite::{Transaction, params};

const KIND: PhotoIndexKind = PhotoIndexKind::People;
const PAGE_SIZE: u32 = 24;

pub(super) fn record(
    tx: &Transaction<'_>,
    observation: u64,
    faces: &[FaceEvidence],
) -> Result<(), ScanError> {
    let mut insert = tx
        .prepare_cached(
            "INSERT INTO people_members(person_id,observation_id,x0,y0,x1,y1,confidence)
         SELECT id,?2,?3,?4,?5,?6,?7 FROM people_groups WHERE id=?1 AND pipeline=?8",
        )
        .map_err(database_error)?;
    for face in faces {
        let id = match face.person {
            Some(id) => sqlite_integer(id, "person")?,
            None => signatures::create(tx, &face.features)?,
        };
        let [x, y, r, b] = face.rect;
        if insert
            .execute(params![
                id,
                sqlite_integer(observation, "observation")?,
                x,
                y,
                r,
                b,
                face.confidence,
                KIND.pipeline()
            ])
            .map_err(database_error)?
            != 1
        {
            return Err(invalid());
        }
    }
    Ok(())
}

impl PeopleStore for SqliteCatalog {
    fn references(&self, features: &[f32]) -> Result<Vec<Reference>, ScanError> {
        signatures::candidates(&self.connection, features)
    }

    fn people(&self, cursor: u64, offset: u32) -> Result<PhotoPeoplePage, ScanError> {
        let cursor = sqlite_integer(cursor, "people cursor")?;
        let has_records = self
            .connection
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM people_groups) OR EXISTS(
              SELECT 1 FROM photo_observations WHERE kind='people')",
                [],
                |r| r.get(0),
            )
            .map_err(database_error)?;
        let mut statement = self
            .connection
            .prepare_cached(
                "WITH page AS (
                SELECT m.person_id, COUNT(*) AS files, MIN(p.id) AS cover
                FROM photo_observations p
                JOIN people_members m ON m.observation_id=p.id
                JOIN asset_locations a ON a.location_id=p.location_id
                   AND a.asset_id=p.asset_id AND a.source_generation=p.source_generation
                JOIN library_roots r ON r.active_scan_id=a.scan_id AND r.id=a.root_id
                WHERE p.kind='people' AND p.pipeline=?1 AND p.id<=?2
                GROUP BY m.person_id ORDER BY files DESC, m.person_id
                LIMIT ?3 OFFSET ?4
            )
            SELECT g.id,g.revision,g.name,page.files,p.location_id,p.asset_id,p.source_generation,
                m.x0,m.y0,m.x1,m.y1
            FROM page JOIN people_groups g ON g.id=page.person_id AND g.pipeline=?1
            JOIN photo_observations p ON p.id=page.cover
            JOIN people_members m ON m.person_id=g.id AND m.observation_id=p.id
            ORDER BY page.files DESC,g.id",
            )
            .map_err(database_error)?;
        let mut rows = statement
            .query(params![KIND.pipeline(), cursor, PAGE_SIZE + 1, offset])
            .map_err(database_error)?;
        let mut people = Vec::new();
        let mut next_offset = None;
        while let Some(row) = rows.next().map_err(database_error)? {
            if people.len() == PAGE_SIZE as usize {
                next_offset = offset.checked_add(PAGE_SIZE);
                break;
            }
            let location: String = row.get(4).map_err(database_error)?;
            let asset: String = row.get(5).map_err(database_error)?;
            let generation =
                sqlite_unsigned(row.get(6).map_err(database_error)?, "source generation")?;
            let Some(cover) = self
                .load_active_location(&location)?
                .filter(|value| value.asset_id == asset && value.source_generation == generation)
            else {
                return Err(invalid());
            };
            let name: String = row.get(2).map_err(database_error)?;
            validate_name(&name)?;
            people.push(PhotoPerson {
                id: sqlite_unsigned(row.get(0).map_err(database_error)?, "person id")?,
                revision: sqlite_unsigned(row.get(1).map_err(database_error)?, "person revision")?,
                name,
                files: sqlite_unsigned(row.get(3).map_err(database_error)?, "person files")?,
                cover,
                left: row.get(7).map_err(database_error)?,
                top: row.get(8).map_err(database_error)?,
                right: row.get(9).map_err(database_error)?,
                bottom: row.get(10).map_err(database_error)?,
            });
        }
        Ok(PhotoPeoplePage {
            people,
            next_offset,
            has_records,
        })
    }

    fn rename_person(&mut self, id: u64, revision: u64, name: &str) -> Result<u64, ScanError> {
        validate_name(name)?;
        let tx = self.begin_user_interactive_write()?;
        let updated = tx
            .execute(
                "UPDATE people_groups SET name=?1,revision=revision+1
             WHERE id=?2 AND revision=?3 AND pipeline=?4 AND EXISTS (
                SELECT 1 FROM people_members m JOIN photo_observations p ON p.id=m.observation_id
                JOIN asset_locations a ON a.location_id=p.location_id AND a.asset_id=p.asset_id
                  AND a.source_generation=p.source_generation
                JOIN library_roots r ON r.active_scan_id=a.scan_id AND r.id=a.root_id
                WHERE m.person_id=?2 AND p.pipeline=?4 AND p.kind='people')",
                params![
                    name,
                    sqlite_integer(id, "person")?,
                    sqlite_integer(revision, "person revision")?,
                    KIND.pipeline()
                ],
            )
            .map_err(database_error)?;
        if updated != 1 {
            return Err(ScanError::new(
                "people_changed",
                "The person has changed or is no longer available",
            ));
        }
        tx.commit().map_err(database_error)?;
        Ok(revision + 1)
    }
}
