use super::exact_duplicates::queries::{
    COMPATIBLE_FINGERPRINT, CURRENT_LOCATIONS, CURRENT_LOCATIONS_BY_GENERATION,
};
use super::{SqliteCatalog, database_error};
use crate::domain::exact_duplicates::EXACT_FINGERPRINT_SCHEME;
use crate::domain::{
    ScanError,
    analysis_settings::{AnalysisInventory, AnalysisPreferences, LibraryAnalysis},
};
use crate::ports::analysis_settings::LibraryAnalysisSettings;
use rusqlite::{Connection, Transaction, params};

pub(super) const VISIBLE_DUPLICATE: &str =
    "(NOT EXISTS(SELECT 1 FROM automatic_analysis WHERE kind='exact' AND enabled=0)
    OR f.source_generation IN (SELECT source_generation FROM retained_duplicate_sources))";

fn key(kind: LibraryAnalysis) -> &'static str {
    match kind {
        LibraryAnalysis::Exact => "exact",
        LibraryAnalysis::Similar => "similar",
        LibraryAnalysis::Smart => "smart",
        LibraryAnalysis::Search => "search",
    }
}

fn settings(db: &Connection) -> Result<AnalysisPreferences, ScanError> {
    let mut statement = db
        .prepare("SELECT kind,enabled FROM automatic_analysis")
        .map_err(database_error)?;
    let mut values = AnalysisPreferences::default();
    let entries = statement
        .query_map([], |row| {
            Ok((row.get::<_, String>(0)?, row.get::<_, bool>(1)?))
        })
        .map_err(database_error)?;
    for entry in entries {
        let (name, enabled) = entry.map_err(database_error)?;
        match name.as_str() {
            "exact" => values.exact = enabled,
            "similar" => values.similar = enabled,
            "smart" => values.smart = enabled,
            "search" => values.search = enabled,
            _ => {
                return Err(ScanError::new(
                    "analysis_kind_invalid",
                    "Unsupported automatic analysis kind",
                ));
            }
        }
    }
    Ok(values)
}

fn capture_confirmed(db: &Transaction<'_>) -> Result<(), ScanError> {
    // Other readers can continue verifying byte identity while duplicate discovery is off.
    db.execute(
        &format!(
            "INSERT INTO retained_duplicate_sources
        SELECT DISTINCT f.source_generation FROM {CURRENT_LOCATIONS}
        JOIN content_fingerprints AS f ON {COMPATIBLE_FINGERPRINT}"
        ),
        [EXACT_FINGERPRINT_SCHEME],
    )
    .map_err(database_error)?;
    Ok(())
}

fn clear_similar(db: &Transaction<'_>) -> Result<(), ScanError> {
    // Stable group identities own preferences, exclusions and ignore decisions across a rebuild.
    db.execute_batch(
        "UPDATE similarity_dispatch SET active_run_id=NULL,lease_until_unix_ms=NULL,
        reference_revision=reference_revision+1 WHERE singleton=1;
        DELETE FROM similarity_match_work;
        DELETE FROM similarity_members;
        DELETE FROM similarity_reference_variants;
        DELETE FROM similarity_references;
        DELETE FROM similarity_variants;
        DELETE FROM similarity_source_failures;
        DELETE FROM similarity_evidence;",
    )
    .map_err(database_error)
}

fn clear_smart(db: &Transaction<'_>) -> Result<(), ScanError> {
    db.execute_batch(
        "UPDATE catalog_state SET revision = revision + 1
            WHERE EXISTS (SELECT 1 FROM classification_predictions);
        DELETE FROM classification_work_items;
        DELETE FROM classification_predictions;
        UPDATE classification_dispatch_state SET epoch=epoch+1, revision=revision+1,
            session_id=NULL,source_cursor=0 WHERE singleton=1;
        UPDATE classification_dispatch_admission SET
            backlog_ceiling=(SELECT next_source_generation - 1 FROM catalog_state),
            arrival_cursor=(SELECT next_source_generation - 1 FROM catalog_state) WHERE singleton=1;
        DELETE FROM classification_source_publications;",
    )
    .map_err(database_error)
}

impl LibraryAnalysisSettings for SqliteCatalog {
    fn analysis_preferences(&self) -> Result<AnalysisPreferences, ScanError> {
        settings(&self.connection)
    }

    fn inventory(&self, kind: LibraryAnalysis) -> Result<AnalysisInventory, ScanError> {
        let db = &self.connection;
        let count = |row: &rusqlite::Row<'_>| super::exact_duplicates::read_unsigned(row, 0);
        let count = match kind {
            LibraryAnalysis::Exact => db.query_row(
                &format!(
                    "SELECT COUNT(*) FROM (
                       SELECT f.digest, f.byte_length
                       FROM content_fingerprints AS f INDEXED BY content_fingerprints_content
                       CROSS JOIN {CURRENT_LOCATIONS_BY_GENERATION}
                       WHERE {COMPATIBLE_FINGERPRINT} AND {VISIBLE_DUPLICATE}
                       GROUP BY f.digest, f.byte_length HAVING COUNT(*) > 1)"
                ),
                [EXACT_FINGERPRINT_SCHEME],
                count,
            ),
            LibraryAnalysis::Similar => {
                db.query_row("SELECT COUNT(*) FROM similarity_evidence", [], count)
            }
            LibraryAnalysis::Smart => db.query_row(
                "SELECT COUNT(*) FROM classification_display_predictions",
                [],
                count,
            ),
            LibraryAnalysis::Search => {
                return Err(ScanError::new(
                    "analysis_inventory_invalid",
                    "The content search index owns its inventory",
                ));
            }
        }
        .map_err(database_error)?;
        let has_records = count > 0
            || match kind {
                LibraryAnalysis::Similar => db.query_row(
                    "SELECT EXISTS(SELECT 1 FROM similarity_source_failures)",
                    [],
                    |row| row.get(0),
                ),
                LibraryAnalysis::Smart => db.query_row(
                    "SELECT EXISTS(SELECT 1 FROM classification_predictions)
                  OR EXISTS(SELECT 1 FROM classification_work_items)",
                    [],
                    |row| row.get(0),
                ),
                _ => Ok(false),
            }
            .map_err(database_error)?;
        Ok(AnalysisInventory { count, has_records })
    }

    fn set_analysis(
        &mut self,
        kind: LibraryAnalysis,
        enabled: bool,
        clear: bool,
    ) -> Result<(), ScanError> {
        if enabled && clear {
            return Err(ScanError::new(
                "analysis_request_invalid",
                "Clearing requires an inactive analysis",
            ));
        }
        let tx = self.begin_write()?;
        if kind == LibraryAnalysis::Exact {
            let was_enabled = settings(&tx)?.exact;
            if enabled || clear || was_enabled {
                tx.execute("DELETE FROM retained_duplicate_sources", [])
                    .map_err(database_error)?;
            }
            if !enabled && !clear && was_enabled {
                capture_confirmed(&tx)?;
            }
        }
        tx.execute(
            "INSERT INTO automatic_analysis(kind,enabled) VALUES(?1,?2)
            ON CONFLICT(kind) DO UPDATE SET enabled=excluded.enabled",
            params![key(kind), enabled],
        )
        .map_err(database_error)?;
        if clear {
            match kind {
                LibraryAnalysis::Similar => clear_similar(&tx)?,
                LibraryAnalysis::Smart => clear_smart(&tx)?,
                LibraryAnalysis::Search | LibraryAnalysis::Exact => {}
            }
        }
        tx.commit().map_err(database_error)
    }
}
