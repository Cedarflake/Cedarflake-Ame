use rusqlite::{Transaction, params};

use crate::domain::{LibraryChangeId, LibraryRootGeneration, ScanError};

use super::super::super::{database_error, sqlite_integer};

pub(super) fn promote(
    transaction: &Transaction<'_>,
    change_id: LibraryChangeId,
    root_id: &str,
    generation: LibraryRootGeneration,
) -> Result<(), ScanError> {
    // A failed existing-root baseline keeps its inventory and current lease. Only its
    // P2 control origin changes; the baseline retains the original opening evidence.
    transaction
        .execute(
            "UPDATE library_change_queue
             SET origin = 'metadata_inventory'
             WHERE id = ?1 AND root_id = ?2 AND root_generation = ?3
               AND origin = 'consistency_audit' AND scope = 'root' AND relative_path = ''
               AND intent_kind = 'freshness_unknown'
               AND status IN ('pending', 'leased', 'retry_wait')
               AND EXISTS (
                 SELECT 1 FROM library_recovery_authorities AS authority
                 JOIN library_persistent_journal_baselines AS baseline
                   ON baseline.change_id = authority.change_id
                  AND baseline.root_id = authority.root_id
                  AND baseline.root_generation = authority.root_generation
                 JOIN library_persistent_journal_checkpoints AS checkpoint
                   ON checkpoint.root_id = authority.root_id
                  AND checkpoint.root_generation = authority.root_generation
                 JOIN library_change_root_state AS active
                   ON active.root_id = authority.root_id
                  AND active.generation = authority.root_generation AND active.is_active = 1
                 WHERE authority.change_id = ?1 AND authority.root_id = ?2
                   AND authority.root_generation = ?3 AND authority.retired_unix_ms IS NULL
                   AND authority.reason = 'existing_root_baseline'
                   AND authority.opening_journal_id = baseline.journal_id
                   AND authority.opening_next_usn = baseline.opening_next_usn
                   AND authority.authorized_unix_ms = baseline.authorized_unix_ms
                   AND baseline.phase <> 'completed' AND baseline.completed_unix_ms IS NULL
                   AND checkpoint.continuity_state = 'recovery_required'
                   AND checkpoint.last_failure_code IS NOT NULL
               )",
            params![
                sqlite_integer(change_id.value(), "fallback change ID")?,
                root_id,
                sqlite_integer(generation.value(), "root generation")?,
            ],
        )
        .map_err(database_error)?;
    Ok(())
}
