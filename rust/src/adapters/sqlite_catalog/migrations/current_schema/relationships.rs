use rusqlite::{Connection, Transaction};

use crate::domain::ScanError;

use super::{database_error, journal_contract};

pub(super) fn validate_all(connection: &Connection) -> Result<(), ScanError> {
    check(
        connection,
        "SELECT EXISTS(SELECT 1 FROM pragma_foreign_key_check)",
    )
}

/// The current schema has already been matched against its DDL. The evidence
/// decoder checks each (run, configuration) pair, the lease audit resolves each
/// creating run, and the display audit resolves both the publication and category.
/// Any additional link opts its entire table back into SQLite's own check.
pub(super) fn validate_remaining(snapshot: &Transaction<'_>) -> Result<(), ScanError> {
    check(
        snapshot,
        "WITH verified(child, field, parent, target) AS (
            VALUES ('classification_predictions', 'run_id', 'classification_runs', 'run_id'),
                   ('classification_predictions', 'configuration_revision',
                     'classification_runs', 'configuration_revision'),
                   ('classification_work_items', 'created_run_id', 'classification_runs', 'run_id'),
                   ('classification_display_predictions', 'publication_id',
                     'classification_predictions', 'publication_id'),
                   ('classification_display_predictions', 'category_id',
                     'classification_categories', 'category_id')
         ),
         remaining AS MATERIALIZED (
            SELECT DISTINCT t.name FROM main.sqlite_schema AS t
            CROSS JOIN pragma_foreign_key_list(t.name, 'main') AS link
            WHERE t.type = 'table' AND NOT EXISTS (
                SELECT 1 FROM verified
                WHERE child = t.name AND field = link.[from]
                  AND parent = link.[table] AND target = link.[to]
            )
         )
         SELECT EXISTS(
            SELECT 1 FROM remaining CROSS JOIN pragma_foreign_key_check(remaining.name, 'main')
         )",
    )
}

fn check(connection: &Connection, sql: &str) -> Result<(), ScanError> {
    let orphan: bool = connection
        .query_row(sql, [], |row| row.get(0))
        .map_err(database_error)?;
    if orphan {
        return Err(journal_contract::values::unverifiable_contract());
    }
    Ok(())
}
