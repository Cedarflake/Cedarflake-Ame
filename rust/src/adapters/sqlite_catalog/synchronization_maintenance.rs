use crate::domain::{LibraryChangeQueuePolicy, ScanError};
use crate::ports::{CatalogRepository, SynchronizationMaintenance};

use super::{SqliteCatalog, database_error, sqlite_unsigned};

impl SynchronizationMaintenance for SqliteCatalog {
    fn enqueue_media_admission_rechecks(
        &mut self,
        now_unix_ms: i64,
        policy: LibraryChangeQueuePolicy,
    ) -> Result<u32, ScanError> {
        self.admit_media_rechecks(now_unix_ms, policy)
    }

    fn enqueue_metadata_rechecks(
        &mut self,
        now_unix_ms: i64,
        policy: LibraryChangeQueuePolicy,
    ) -> Result<u32, ScanError> {
        self.admit_metadata_rechecks(now_unix_ms, policy)
    }

    fn prepare_synchronization_startup(
        &mut self,
        now_unix_ms: i64,
        policy: LibraryChangeQueuePolicy,
    ) -> Result<u32, ScanError> {
        let scans = {
            let mut statement = self
                .connection
                .prepare(
                    "SELECT scans.id, scans.issue_count
                     FROM scan_runs AS scans
                     WHERE scans.status IN ('running', 'paused')
                       AND scans.scan_owner = 'authoritative_recovery'
                     ORDER BY scans.id",
                )
                .map_err(database_error)?;
            let rows = statement
                .query_map([], |row| {
                    Ok((row.get::<_, String>(0)?, row.get::<_, i64>(1)?))
                })
                .map_err(database_error)?;
            let mut scans = Vec::new();
            for row in rows {
                let (scan_id, issue_count) = row.map_err(database_error)?;
                scans.push((scan_id, sqlite_unsigned(issue_count, "scan issue count")?));
            }
            scans
        };
        let retired_scan_count = u32::try_from(scans.len()).unwrap_or(u32::MAX);
        for (scan_id, issue_count) in scans {
            self.abandon_scan(&scan_id, "superseded", issue_count)?;
        }
        let transaction = self.begin_write()?;
        transaction
            .execute(
                "UPDATE library_change_queue
                 SET status = 'superseded', next_retry_unix_ms = NULL,
                     lease_expires_unix_ms = NULL, authoritative_scan_id = NULL,
                     superseded_by_change_id = NULL, last_failure_code = NULL,
                     last_failure_message = NULL, updated_unix_ms = ?1
                 WHERE origin = 'consistency_audit'
                   AND intent_kind = 'reconcile' AND scope = 'root'
                   AND status IN ('pending', 'leased', 'retry_wait')",
                [now_unix_ms],
            )
            .map_err(database_error)?;
        resume_contended_changes(&transaction, now_unix_ms, policy.max_attempts)?;
        transaction.commit().map_err(database_error)?;
        Ok(retired_scan_count)
    }
}

fn resume_contended_changes(
    transaction: &rusqlite::Transaction<'_>,
    now_unix_ms: i64,
    max_attempts: u32,
) -> Result<(), ScanError> {
    // Older clients charged a rejected publication to the file retry budget.
    // Only refund that last attempt if it leaves the worker eligible for a fresh lease.
    transaction
        .execute(
            "UPDATE library_change_queue AS queue
             SET status = 'pending', ready_unix_ms = ?1, updated_unix_ms = ?1,
                 attempt_count = attempt_count - 1,
                 last_failure_code = NULL, last_failure_message = NULL
             WHERE status = 'retry_wait' AND attempt_count BETWEEN 1 AND ?2
               AND next_retry_unix_ms IS NULL AND lease_expires_unix_ms IS NULL
               AND authoritative_scan_id IS NULL AND superseded_by_change_id IS NULL
               AND last_failure_code IN (
                 'incremental_catalog_revision_changed', 'incremental_preview_state_changed'
               )
               AND (scope = 'path' OR (
                 origin = 'live_notification' AND scope = 'subtree' AND intent_kind = 'reconcile'
                 AND relative_path <> '' AND previous_relative_path IS NULL
               ))
               AND EXISTS (
                 SELECT 1 FROM library_change_root_state AS root
                 WHERE root.root_id = queue.root_id AND root.generation = queue.root_generation
                   AND root.is_active = 1
               )",
            [now_unix_ms, i64::from(max_attempts)],
        )
        .map_err(database_error)?;
    Ok(())
}
