use rusqlite::{OptionalExtension, Transaction, params};

use crate::domain::{
    PersistentJournalBaseline, PersistentJournalBaselineClosingBoundary, ScanError,
};

use super::super::{database_error, sqlite_integer};
use super::require_active_root_generation;

pub(super) fn establish(
    transaction: &Transaction<'_>,
    baseline: &PersistentJournalBaseline,
    boundary: &PersistentJournalBaselineClosingBoundary,
    catalog_revision: u64,
) -> Result<usize, ScanError> {
    require_active_root_generation(transaction, &baseline.root_id, baseline.root_generation)?;
    release_retired_generation(transaction, baseline)?;
    transaction
        .execute(
            "INSERT INTO library_persistent_journal_checkpoints(
               root_id, root_generation, volume_guid, volume_serial,
               root_reference_version, root_file_reference, journal_id,
               next_unread_usn, captured_exclusive_end, covered_catalog_revision,
               protocol_version, contract_version, continuity_state,
               last_failure_code, last_failure_message, updated_unix_ms
             ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12,
                       'catching_up', NULL, NULL, ?13)",
            params![
                baseline.root_id,
                sqlite_integer(baseline.root_generation.value(), "root generation")?,
                baseline.volume.volume_guid,
                baseline.volume.canonical_serial(),
                i64::from(baseline.root_file_reference.record_version()),
                baseline.root_file_reference.as_bytes(),
                baseline.journal_id.to_canonical_text(),
                baseline.opening_next_usn.to_canonical_text(),
                boundary.closing_next_usn.to_canonical_text(),
                sqlite_integer(catalog_revision, "catalog revision")?,
                i64::from(baseline.protocol_version),
                i64::from(baseline.contract_version),
                boundary.captured_unix_ms,
            ],
        )
        .map_err(database_error)
}

fn release_retired_generation(
    transaction: &Transaction<'_>,
    baseline: &PersistentJournalBaseline,
) -> Result<(), ScanError> {
    let previous_generation = transaction
        .query_row(
            "SELECT root_generation FROM library_persistent_journal_checkpoints WHERE root_id = ?1",
            [&baseline.root_id],
            |row| row.get::<_, i64>(0),
        )
        .optional()
        .map_err(database_error)?;
    let Some(previous_generation) = previous_generation else {
        return Ok(());
    };
    // The single checkpoint slot is mutable execution state. Generation-keyed journal
    // windows, ranges and recovery history remain owned by their retirement boundaries.
    let released = transaction
        .execute(
            "DELETE FROM library_persistent_journal_checkpoints
             WHERE root_id = ?1 AND root_generation = ?2 AND root_generation < ?3
               AND EXISTS (
                 SELECT 1 FROM library_persistent_journal_root_state AS retired
                 WHERE retired.root_id = ?1 AND retired.root_generation = ?2
                   AND retired.capability_state = 'live_only'
                   AND retired.continuity_state = 'unavailable'
                   AND retired.last_failure_code = 'root_generation_retired'
               )
               AND NOT EXISTS (
                 SELECT 1 FROM library_root_publication_namespaces AS namespace
                 WHERE namespace.root_id = ?1 AND namespace.root_generation = ?2
               )
               AND NOT EXISTS (
                 SELECT 1 FROM library_recovery_authorities AS authority
                 WHERE authority.root_id = ?1 AND authority.root_generation = ?2
                   AND authority.retired_unix_ms IS NULL
               )
               AND NOT EXISTS (
                 SELECT 1 FROM library_change_queue AS queue
                 WHERE queue.root_id = ?1 AND queue.root_generation = ?2
                   AND queue.status IN ('pending', 'leased', 'retry_wait')
               )",
            params![
                baseline.root_id,
                previous_generation,
                sqlite_integer(baseline.root_generation.value(), "root generation")?,
            ],
        )
        .map_err(database_error)?;
    if released != 1 {
        return Err(ScanError::new(
            "persistent_journal_baseline_checkpoint_conflict",
            "The baseline cannot replace a checkpoint without retired generation authority",
        ));
    }
    Ok(())
}
