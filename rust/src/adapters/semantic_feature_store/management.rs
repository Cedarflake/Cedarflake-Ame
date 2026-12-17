use super::{SqliteSemanticFeatureStore, database_error, storage};
use crate::domain::{ScanError, analysis_settings::AnalysisInventory};
use crate::ports::semantic_features::SemanticFeatureRepository;
use std::path::Path;

#[cfg(all(windows, feature = "classification-worker"))]
use crate::ports::semantic_features::SemanticIndexMaintenance;

#[cfg(all(windows, feature = "classification-worker"))]
struct Maintenance;

#[cfg(all(windows, feature = "classification-worker"))]
impl SemanticIndexMaintenance for Maintenance {
    fn inventory(&self, directory: &Path) -> Result<AnalysisInventory, ScanError> {
        SqliteSemanticFeatureStore::inventory(directory)
    }

    fn clear_index(&self, directory: &Path) -> Result<(), ScanError> {
        SqliteSemanticFeatureStore::clear_index(directory)
    }

    fn recover(&self, directory: &Path) -> Result<(), ScanError> {
        SqliteSemanticFeatureStore::recover(directory)
    }
}

impl SqliteSemanticFeatureStore {
    #[cfg(all(windows, feature = "classification-worker"))]
    pub(crate) fn maintenance() -> impl SemanticIndexMaintenance {
        Maintenance
    }

    pub(crate) fn inventory(directory: &Path) -> Result<AnalysisInventory, ScanError> {
        let Some(store) = storage::existing(directory)? else {
            return Ok(AnalysisInventory {
                count: 0,
                has_records: false,
            });
        };
        let stats = store.storage()?;
        Ok(AnalysisInventory {
            count: stats.features,
            has_records: stats.features > 0 || stats.budget_reached,
        })
    }

    pub(crate) fn clear_index(directory: &Path) -> Result<(), ScanError> {
        let Some(mut store) = storage::existing(directory)? else {
            return Ok(());
        };
        store.storage()?;
        let tx = store
            .connection
            .transaction_with_behavior(rusqlite::TransactionBehavior::Immediate)
            .map_err(database_error)?;
        // Keep the next publication distinct from a reader's pre-clear snapshot.
        tx.execute_batch(
            "DELETE FROM image_features;
            UPDATE sqlite_sequence SET seq=seq+1 WHERE name='image_features';
            UPDATE semantic_store_state SET
            generation=COALESCE((SELECT seq FROM sqlite_sequence WHERE name='image_features'),0),
            feature_count=0, accounted_bytes=0, budget_reached=0 WHERE singleton=1;",
        )
        .map_err(database_error)?;
        tx.commit().map_err(database_error)
    }
}
