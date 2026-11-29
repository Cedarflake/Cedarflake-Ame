use rusqlite::{Connection, Transaction};

use crate::domain::ScanError;

use super::{SCHEMA_VERSION, current_schema, database_error};

// Beta 1 could supersede an inventory after replacing its namespace without retiring
// the old baseline. Require the complete retired-generation relationship before cleanup.
const REPLACED_INVENTORIES: &str =
    "SELECT authority.root_id, authority.root_generation,
            MAX(authority.authorized_unix_ms, queue.updated_unix_ms, state.updated_unix_ms)
     FROM library_recovery_authorities AS authority
     JOIN library_change_queue AS queue ON queue.id = authority.change_id
       AND queue.root_id = authority.root_id AND queue.root_generation = authority.root_generation
     JOIN library_change_queue_lanes AS lane ON lane.change_id = queue.id
     JOIN library_metadata_inventory_runs AS run ON run.id = authority.run_id
       AND run.root_id = authority.root_id AND run.root_generation = authority.root_generation
     JOIN library_persistent_journal_baselines AS baseline ON baseline.change_id = authority.change_id
       AND baseline.root_id = authority.root_id AND baseline.root_generation = authority.root_generation
     JOIN library_persistent_journal_root_state AS journal ON journal.root_id = authority.root_id
       AND journal.root_generation = authority.root_generation
     JOIN library_change_root_state AS state ON state.root_id = authority.root_id
     JOIN library_roots AS root ON root.id = state.root_id
     JOIN library_root_publication_namespaces AS namespace ON namespace.root_id = root.id
       AND namespace.root_generation = state.generation
     WHERE authority.retired_unix_ms IS NULL AND authority.reason = 'existing_root_baseline'
       AND authority.opening_journal_id = baseline.journal_id
       AND authority.opening_next_usn = baseline.opening_next_usn
       AND authority.authorized_unix_ms = baseline.authorized_unix_ms
       AND baseline.phase = 'inventory' AND baseline.closing_next_usn IS NULL
       AND baseline.completed_unix_ms IS NULL
       AND lane.lane = 'p2_recovery' AND queue.status = 'superseded'
       AND queue.scope = 'root' AND queue.relative_path = ''
       AND queue.next_retry_unix_ms IS NULL AND queue.lease_expires_unix_ms IS NULL
       AND queue.superseded_by_change_id IS NULL
       AND run.status = 'superseded' AND run.absence_authority = 0
       AND run.last_issue_code = 'metadata_inventory_newer_epoch'
       AND journal.continuity_state = 'unavailable'
       AND journal.last_failure_code = 'root_generation_retired'
       AND state.is_active = 1 AND state.generation > authority.root_generation
       AND root.active_scan_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM library_root_publication_namespaces AS old_namespace
         WHERE old_namespace.root_id = authority.root_id
           AND old_namespace.root_generation = authority.root_generation)
       AND NOT EXISTS (SELECT 1 FROM library_metadata_inventory_runs AS other
         WHERE other.root_id = authority.root_id AND other.root_generation = authority.root_generation
           AND other.id <> authority.run_id)
       AND NOT EXISTS (SELECT 1 FROM library_persistent_journal_baselines AS other
         WHERE other.root_id = authority.root_id AND other.root_generation = authority.root_generation
           AND other.change_id <> authority.change_id)
       AND NOT EXISTS (SELECT 1 FROM library_recovery_authorities AS other
         WHERE other.root_id = authority.root_id AND other.root_generation = authority.root_generation
           AND other.change_id <> authority.change_id AND other.retired_unix_ms IS NULL)
       AND NOT EXISTS (SELECT 1 FROM library_live_gap_recovery_claims AS claim
         WHERE claim.root_id = authority.root_id AND claim.root_generation = authority.root_generation)
       AND NOT EXISTS (SELECT 1 FROM library_metadata_inventory_frontier AS frontier
         WHERE frontier.run_id = run.id AND frontier.state <> 'completed')";

pub(super) fn needed(connection: &Connection) -> Result<bool, ScanError> {
    current_schema::validate_current_schema_structure(connection)?;
    connection
        .query_row(
            &format!("SELECT EXISTS({REPLACED_INVENTORIES})"),
            [],
            |row| row.get(0),
        )
        .map_err(database_error)
}

pub(super) fn apply(transaction: &Transaction<'_>) -> Result<(), ScanError> {
    current_schema::validate_current_schema_structure(transaction)?;
    let candidates = {
        let mut statement = transaction
            .prepare(&format!("{REPLACED_INVENTORIES} LIMIT 257"))
            .map_err(database_error)?;
        statement
            .query_map([], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, i64>(1)?,
                    row.get::<_, i64>(2)?,
                ))
            })
            .map_err(database_error)?
            .collect::<rusqlite::Result<Vec<_>>>()
            .map_err(database_error)?
    };
    if candidates.is_empty() {
        return Ok(());
    }
    if candidates.len() > 256 {
        return Err(ScanError::new(
            "catalog_replaced_inventory_repair_limit",
            "Retired inventory recovery exceeds the bounded generation limit",
        ));
    }
    super::metadata_inventory_contract::validate_with_depth(
        transaction,
        current_schema::ContractValidationDepth::Full,
    )?;
    super::inventory_spool_contract::validate_version_with_depth(
        transaction,
        SCHEMA_VERSION,
        current_schema::ContractValidationDepth::Full,
    )?;
    for (root_id, generation, now) in candidates {
        super::super::root_inventory_retirement::retire_inventory(
            transaction,
            &root_id,
            generation,
            now,
            || Ok(()),
        )?;
    }
    Ok(())
}
