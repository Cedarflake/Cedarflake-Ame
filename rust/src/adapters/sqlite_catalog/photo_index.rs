mod people;

use super::{SqliteCatalog, database_error, sqlite_integer};
use crate::domain::exact_duplicates::FingerprintCandidate;
use crate::domain::photo_index::{
    IndexKey, IndexPolicy, PhotoIndexKind, PhotoIndexProgress, PhotoObservation, PhotoText,
};
use crate::domain::photo_quality::{PhotoQualityCounts, QualityIssue};
use crate::domain::{AssetLocationView, ScanError};
use crate::ports::photo_index::{PhotoIndexStore, PlaceSummary};
use crate::ports::{CatalogRepository, IncrementalCatalogRepository};
use rusqlite::{OptionalExtension, params};

const ACTIVE:&str="FROM asset_locations a INDEXED BY asset_locations_gallery_search
 JOIN library_roots r ON r.active_scan_id=a.scan_id AND r.id=a.root_id
 LEFT JOIN photo_observations p ON p.kind=?1 AND p.pipeline=?2
 AND p.location_id=a.location_id AND p.source_generation=a.source_generation AND p.asset_id=a.asset_id";

fn invalid() -> ScanError {
    ScanError::new(
        "photo_index_invalid",
        "The stored observation does not match its analysis contract",
    )
}

impl PhotoIndexStore for SqliteCatalog {
    fn index_enabled(&self, policy: IndexPolicy) -> Result<bool, ScanError> {
        self.connection
            .query_row(
                "SELECT COALESCE((SELECT enabled FROM photo_index_settings WHERE kind=?1),?2)",
                params![policy.kind.key(), policy.enabled_by_default],
                |row| row.get(0),
            )
            .map_err(database_error)
    }

    fn set_index_enabled(
        &mut self,
        kind: PhotoIndexKind,
        enabled: bool,
        clear: bool,
    ) -> Result<(), ScanError> {
        if enabled && clear {
            return Err(invalid());
        }
        let tx = self.begin_user_interactive_write()?;
        tx.execute(
            "INSERT INTO photo_index_settings(kind,enabled) VALUES (?1,?2)
          ON CONFLICT(kind) DO UPDATE SET enabled=excluded.enabled",
            params![kind.key(), enabled],
        )
        .map_err(database_error)?;
        if clear {
            let removed = tx
                .execute("DELETE FROM photo_observations WHERE kind=?1", [kind.key()])
                .map_err(database_error)?;
            if kind == PhotoIndexKind::People {
                tx.execute("DELETE FROM people_groups", [])
                    .map_err(database_error)?;
            }
            if removed > 0 {
                tx.execute("UPDATE catalog_state SET revision = revision + 1", [])
                    .map_err(database_error)?;
            }
        }
        tx.commit().map_err(database_error)
    }

    fn index_counts(&self, kind: PhotoIndexKind) -> Result<PhotoIndexProgress, ScanError> {
        // Count all four issues during the existing scan, without opening four separate galleries.
        let extra = if kind == PhotoIndexKind::Quality {
            [
                QualityIssue::SoftFocus,
                QualityIssue::Underexposed,
                QualityIssue::Overexposed,
                QualityIssue::Small,
            ]
            .into_iter()
            .map(|issue| {
                format!(
                    ", COUNT(*) FILTER (WHERE instr(' '||p.search_text||' ', ' {} ')>0)",
                    issue.key()
                )
            })
            .collect::<String>()
        } else {
            String::new()
        };
        // Names can outlive all currently visible locations. Keep erasure available for them.
        self.connection
            .query_row(
                &format!(
                    "SELECT COUNT(*), COUNT(p.id)-COUNT(p.issue), COUNT(p.issue),
                            COALESCE(MAX(p.id),0),
                            EXISTS(SELECT 1 FROM photo_observations WHERE kind=?1)
                            OR (?1='people' AND EXISTS(SELECT 1 FROM people_groups)) {extra}
                     {ACTIVE}"
                ),
                params![kind.key(), kind.pipeline()],
                |row| {
                    Ok(PhotoIndexProgress {
                        total: row.get::<_, i64>(0)? as u64,
                        completed: row.get::<_, i64>(1)? as u64,
                        skipped: row.get::<_, i64>(2)? as u64,
                        cursor: row.get::<_, i64>(3)? as u64,
                        has_records: row.get(4)?,
                        quality_counts: if kind == PhotoIndexKind::Quality {
                            Some(PhotoQualityCounts {
                                soft_focus: row.get::<_, i64>(5)? as u64,
                                underexposed: row.get::<_, i64>(6)? as u64,
                                overexposed: row.get::<_, i64>(7)? as u64,
                                small: row.get::<_, i64>(8)? as u64,
                            })
                        } else {
                            None
                        },
                        ..Default::default()
                    })
                },
            )
            .map_err(database_error)
    }

    fn index_page(
        &self,
        kind: PhotoIndexKind,
        priority: bool,
        after: i64,
    ) -> Result<Vec<IndexKey>, ScanError> {
        let mut query=self.connection.prepare_cached(&format!(
            "SELECT a.gallery_search_id,a.location_id {ACTIVE}
             WHERE a.gallery_search_id>?3 AND p.id IS NULL
               AND (?1!='text' OR (lower(a.relative_path) LIKE '%screenshot%' OR lower(a.relative_path) LIKE '%screen shot%'
                    OR a.relative_path LIKE '%屏幕截图%' OR a.relative_path LIKE '%スクリーンショット%')=?4)
             ORDER BY a.gallery_search_id LIMIT 32"
        )).map_err(database_error)?;
        query
            .query_map(
                params![kind.key(), kind.pipeline(), after, priority],
                |row| {
                    Ok(IndexKey {
                        position: row.get(0)?,
                        location_id: row.get(1)?,
                    })
                },
            )
            .map_err(database_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(database_error)
    }

    fn index_candidate(
        &self,
        kind: PhotoIndexKind,
        id: &str,
    ) -> Result<Option<FingerprintCandidate>, ScanError> {
        let Some(location) = self.load_active_location(id)? else {
            return Ok(None);
        };
        let existing: bool = self
            .connection
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM photo_observations WHERE kind=?1 AND pipeline=?2
               AND location_id=?3 AND source_generation=?4 AND asset_id=?5)",
                params![
                    kind.key(),
                    kind.pipeline(),
                    id,
                    sqlite_integer(location.source_generation, "source generation")?,
                    location.asset_id
                ],
                |row| row.get(0),
            )
            .map_err(database_error)?;
        if existing {
            return Ok(None);
        }
        Ok(self
            .load_incremental_catalog_root(&location.root_id)?
            .map(|root| FingerprintCandidate { location, root }))
    }

    fn record_observation(
        &mut self,
        policy: IndexPolicy,
        run: &str,
        location: &AssetLocationView,
        observation: Result<&PhotoObservation, &str>,
    ) -> Result<Option<u64>, ScanError> {
        let kind = policy.kind;
        let (payload, text, issue) = match observation {
            Ok(value) if value.kind() == kind && value.valid() => {
                let payload = match value {
                    // Membership owns the geometry. Keep only one embedding per group.
                    PhotoObservation::People(faces) => format!("{{\"faces\":{}}}", faces.len()),
                    _ => serde_json::to_string(value).map_err(|_| invalid())?,
                };
                (Some(payload), value.search_text(), None)
            }
            Ok(_) => return Err(invalid()),
            Err(code) => (None, String::new(), Some(code)),
        };
        let generation = sqlite_integer(location.source_generation, "source generation")?;
        let tx = self.begin_write()?;
        let inserted=tx.execute(
            "INSERT INTO photo_observations(kind,pipeline,run_id,asset_id,location_id,source_generation,payload,search_text,issue)
               SELECT ?1,?2,?3,?4,?5,?6,?7,?8,?9 WHERE EXISTS(
                 SELECT 1 FROM asset_locations a JOIN library_roots r ON r.active_scan_id=a.scan_id
                 WHERE a.asset_id=?4 AND a.location_id=?5 AND a.source_generation=?6 AND a.scan_id=?10)
               AND COALESCE((SELECT enabled FROM photo_index_settings WHERE kind=?1),?11)
               ON CONFLICT(kind,pipeline,location_id,source_generation,asset_id) DO NOTHING",
            params![
                kind.key(), kind.pipeline(), run, location.asset_id, location.location_id,
                generation, payload, text, issue, location.scan_id, policy.enabled_by_default
            ],
        ).map_err(database_error)?;
        let cursor = (inserted == 1).then(|| tx.last_insert_rowid() as u64);
        if let (Some(id), Ok(PhotoObservation::People(faces))) = (cursor, observation) {
            people::record(&tx, id, faces)?;
        }
        tx.commit().map_err(database_error)?;
        Ok(cursor)
    }

    fn photo_text(&self, location: &str, generation: u64) -> Result<Option<PhotoText>, ScanError> {
        let row:Option<(Option<String>,Option<String>)>=self.connection.query_row(
            "SELECT p.payload,p.issue FROM photo_observations p
             JOIN asset_locations a ON a.location_id=p.location_id AND a.source_generation=p.source_generation AND a.asset_id=p.asset_id
             JOIN library_roots r ON r.active_scan_id=a.scan_id
             WHERE p.kind='text' AND p.pipeline=?1 AND p.location_id=?2 AND p.source_generation=?3",
            params![PhotoIndexKind::Text.pipeline(),location,sqlite_integer(generation,"source generation")?],|r|Ok((r.get(0)?,r.get(1)?))
        ).optional().map_err(database_error)?;
        let Some((payload, issue)) = row else {
            return Ok(None);
        };
        let lines = match payload {
            Some(json) => {
                match serde_json::from_str::<PhotoObservation>(&json).map_err(|_| invalid())? {
                    item @ PhotoObservation::Text(_) if !item.valid() => return Err(invalid()),
                    PhotoObservation::Text(lines) => lines,
                    _ => return Err(invalid()),
                }
            }
            None => vec![],
        };
        Ok(Some(PhotoText { lines, issue }))
    }

    fn place_summaries(&self, cursor: u64, offset: u32) -> Result<Vec<PlaceSummary>, ScanError> {
        use super::location_row_read::ASSET_COLUMNS;
        use crate::domain::photo_place::PAGE_SIZE;

        // Resolve the cover in this statement so counts and thumbnails share one
        // snapshot. Only the current page needs full location rows.
        let mut statement = self
            .connection
            .prepare_cached(&format!(
                "WITH page AS (
                    SELECT p.search_text AS area, COUNT(*) AS files,
                           COALESCE(MIN(a.rowid) FILTER (WHERE a.preview_status <> 'failed'),
                                    MIN(a.rowid)) AS cover
                    FROM photo_observations p
                    JOIN asset_locations a ON a.location_id = p.location_id
                        AND a.source_generation = p.source_generation AND a.asset_id = p.asset_id
                    JOIN library_roots r ON r.active_scan_id = a.scan_id AND r.id = a.root_id
                    WHERE p.kind = 'places' AND p.pipeline = ?1 AND p.id <= ?2 AND p.search_text <> ''
                    GROUP BY p.search_text
                    ORDER BY files DESC, area
                    LIMIT ?3 OFFSET ?4
                )
                SELECT {ASSET_COLUMNS}, page.area, page.files
                FROM page JOIN asset_locations locations ON locations.rowid = page.cover
                ORDER BY page.files DESC, page.area"
            ))
            .map_err(database_error)?;
        let rows = statement
            .query_map(
                params![
                    PhotoIndexKind::Places.pipeline(),
                    sqlite_integer(cursor, "place cursor")?,
                    PAGE_SIZE + 1,
                    offset
                ],
                |row| {
                    Ok((
                        row.get::<_, String>("area")?,
                        row.get::<_, i64>("files")?,
                        super::read_stored_asset(row)?,
                    ))
                },
            )
            .map_err(database_error)?;
        rows.map(|row| {
            let (key, count, cover) = row.map_err(database_error)?;
            Ok(PlaceSummary {
                area_id: key.parse().map_err(|_| invalid())?,
                files: super::sqlite_unsigned(count, "place count")?,
                cover: super::stored_asset_view(cover)?,
            })
        })
        .collect()
    }

    fn photo_coordinates(
        &self,
        location: &str,
        generation: u64,
    ) -> Result<Option<crate::domain::photo_place::PhotoCoordinates>, ScanError> {
        let payload: Option<String> = self
            .connection
            .query_row(
                "SELECT p.payload FROM photo_observations p
             JOIN asset_locations a ON a.location_id=p.location_id
                AND a.source_generation=p.source_generation AND a.asset_id=p.asset_id
             JOIN library_roots r ON r.active_scan_id=a.scan_id AND r.id=a.root_id
             WHERE p.kind='places' AND p.pipeline=?1 AND p.location_id=?2
                AND p.source_generation=?3 AND p.issue IS NULL",
                params![
                    PhotoIndexKind::Places.pipeline(),
                    location,
                    sqlite_integer(generation, "source generation")?
                ],
                |row| row.get(0),
            )
            .optional()
            .map_err(database_error)?;
        let Some(payload) = payload else {
            return Ok(None);
        };
        let result: PhotoObservation = serde_json::from_str(&payload).map_err(|_| invalid())?;
        if !result.valid() {
            return Err(invalid());
        }
        let PhotoObservation::Location(point) = result else {
            return Err(invalid());
        };
        Ok(point.map(|p| p.coordinates))
    }

    fn retry_skipped(&mut self, kind: PhotoIndexKind) -> Result<(), ScanError> {
        let tx = self.begin_write()?;
        tx.execute(
            "DELETE FROM photo_observations WHERE kind=?1 AND pipeline=?2 AND issue IS NOT NULL",
            params![kind.key(), kind.pipeline()],
        )
        .map_err(database_error)?;
        tx.commit().map_err(database_error)
    }

    fn discard_retired(&mut self, kind: PhotoIndexKind) -> Result<usize, ScanError> {
        let tx = self.begin_write()?;
        let count=tx.execute("DELETE FROM photo_observations WHERE id IN (
            SELECT p.id FROM photo_observations p WHERE p.kind=?1 AND NOT EXISTS (
                SELECT 1 FROM asset_locations a JOIN library_roots r ON r.active_scan_id=a.scan_id
                WHERE a.asset_id=p.asset_id AND a.location_id=p.location_id AND a.source_generation=p.source_generation
            ) LIMIT 256)",[kind.key()]).map_err(database_error)?;
        tx.commit().map_err(database_error)?;
        Ok(count)
    }
}

#[cfg(test)]
mod tests;
