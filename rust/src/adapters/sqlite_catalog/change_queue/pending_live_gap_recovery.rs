use rusqlite::{Transaction, params};

use crate::domain::{LibraryChangeId, LibraryRootGeneration, ScanError};

use super::{database_error, mark_superseded, sqlite_integer, transfer_catch_up_lineage};

pub(in crate::adapters::sqlite_catalog) fn transfer(
    transaction: &Transaction<'_>,
    root_id: &str,
    root_generation: LibraryRootGeneration,
    recovery_change_id: LibraryChangeId,
    consumed_unix_ms: i64,
) -> Result<u32, ScanError> {
    let stored_change_ids = {
        let mut statement = transaction
            .prepare(
                "SELECT gap_change_id
                 FROM library_live_gap_recovery_claims
                 WHERE root_id = ?1 AND root_generation = ?2
                   AND consumer_kind = 'pending_journal'
                 ORDER BY gap_change_id",
            )
            .map_err(database_error)?;
        statement
            .query_map(
                params![
                    root_id,
                    sqlite_integer(root_generation.value(), "root generation")?,
                ],
                |row| row.get::<_, i64>(0),
            )
            .map_err(database_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(database_error)?
    };
    if stored_change_ids.is_empty() {
        return Ok(0);
    }

    let authority_is_allowlisted = transaction
        .query_row(
            "SELECT EXISTS(
               SELECT 1 FROM library_recovery_authorities
               WHERE change_id = ?1 AND root_id = ?2 AND root_generation = ?3
                 AND retired_unix_ms IS NULL
                 AND reason IN (
                   'journal_gap', 'journal_reset', 'journal_trim',
                   'journal_reconstruction_failure', 'containment_failure',
                   'broker_after_current_failure', 'watcher_uncovered_gap'
                 )
             )",
            params![
                sqlite_integer(recovery_change_id.value(), "recovery change ID")?,
                root_id,
                sqlite_integer(root_generation.value(), "root generation")?,
            ],
            |row| row.get::<_, bool>(0),
        )
        .map_err(database_error)?;
    if !authority_is_allowlisted {
        return Err(ScanError::new(
            "live_gap_recovery_authority_invalid",
            "A pending live gap requires an allowlisted independent P2 recovery authority",
        ));
    }
    let mut consumed = 0_u32;
    for stored_change_id in stored_change_ids {
        let gap_change_id =
            LibraryChangeId::new(u64::try_from(stored_change_id).map_err(|_| {
                ScanError::new(
                    "library_change_id_invalid",
                    "The live gap change ID is invalid",
                )
            })?)
            .ok_or_else(|| {
                ScanError::new(
                    "library_change_id_invalid",
                    "The live gap change ID is invalid",
                )
            })?;
        transfer_catch_up_lineage(transaction, [gap_change_id], recovery_change_id)?;
        let updated = transaction
            .execute(
                "UPDATE library_live_gap_recovery_claims
                 SET consumer_kind = 'metadata_inventory_control',
                     source_range_id = NULL, recovery_change_id = ?1,
                     consumed_unix_ms = ?2
                 WHERE gap_change_id = ?3 AND consumer_kind = 'pending_journal'",
                params![
                    sqlite_integer(recovery_change_id.value(), "recovery change ID")?,
                    consumed_unix_ms,
                    stored_change_id,
                ],
            )
            .map_err(database_error)?;
        if updated != 1
            || mark_superseded(
                transaction,
                [gap_change_id],
                Some(recovery_change_id),
                consumed_unix_ms,
            )? != 1
        {
            return Err(ScanError::new(
                "live_gap_recovery_consumer_conflict",
                "The P0 live gap changed before its P2 recovery ownership became durable",
            ));
        }
        consumed = consumed.saturating_add(1);
    }
    Ok(consumed)
}
