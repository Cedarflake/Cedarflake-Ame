use rusqlite::{Connection, TransactionBehavior};

use crate::domain::ScanError;

use super::{SQLITE_APPLICATION_ID, database_error, schema_shape};

const VIEWS: &[(&str, &str)] = &[
    ("classification_retained_display_projection", "CREATE VIEW classification_retained_display_projection AS
        SELECT display.publication_id, display.fingerprint_scheme, display.digest,
          display.byte_length, display.category_id, display.review
        FROM classification_display_predictions AS display
        JOIN classification_display_state AS retained ON retained.singleton = 1
          AND retained.generation = display.generation
        JOIN classification_state AS state ON state.singleton = 1
          AND state.active_rules = retained.rules_revision
          AND state.configuration_revision IS retained.configuration_revision
        JOIN classification_rule_members AS member ON member.rules_revision = state.active_rules
          AND member.category_id = display.category_id
        LEFT JOIN classification_display_category_floors AS floor ON floor.category_id = display.category_id
        WHERE display.publication_id >= COALESCE(floor.first_publication_id, 1)"),
    ("classification_current_display_projection", "CREATE VIEW classification_current_display_projection AS
        SELECT prediction.* FROM classification_prediction_projection AS prediction
        LEFT JOIN classification_display_category_floors AS floor USING(category_id)
        WHERE prediction.publication_id >= COALESCE(floor.first_publication_id, 1)
          AND NOT EXISTS (
            SELECT 1 FROM classification_retained_display_projection AS display
            WHERE display.fingerprint_scheme = prediction.fingerprint_scheme
              AND display.digest = prediction.digest AND display.byte_length = prediction.byte_length
          )"),
];

pub(super) fn install(connection: &Connection) -> Result<(), ScanError> {
    connection
        .execute_batch(
            "INSERT INTO classification_display_predictions
          (fingerprint_scheme, digest, byte_length, publication_id, generation, category_id, review)
         SELECT current.fingerprint_scheme, current.digest, current.byte_length,
           current.publication_id, state.generation, current.category_id, current.review
         FROM classification_current_display_projection AS current
         CROSS JOIN classification_display_state AS state WHERE state.singleton = 1
           AND current.publication_id = (
             SELECT MAX(latest.publication_id) FROM classification_current_display_projection AS latest
             WHERE latest.fingerprint_scheme = current.fingerprint_scheme
               AND latest.digest = current.digest AND latest.byte_length = current.byte_length)
         ON CONFLICT(fingerprint_scheme, digest, byte_length) DO UPDATE SET
           publication_id = excluded.publication_id, generation = excluded.generation,
           category_id = excluded.category_id, review = excluded.review;",
        )
        .map_err(database_error)?;
    connection
        .execute_batch(
            "DROP VIEW classification_current_display_projection;
         DROP VIEW classification_retained_display_projection;",
        )
        .map_err(database_error)?;
    for (_, sql) in VIEWS {
        connection.execute_batch(sql).map_err(database_error)?;
    }
    Ok(())
}

pub(super) fn upgrade(connection: &mut Connection) -> Result<(), ScanError> {
    let transaction = connection
        .transaction_with_behavior(TransactionBehavior::Immediate)
        .map_err(database_error)?;
    let markers: (i64, i64, i64) = transaction.query_row(
        "SELECT (SELECT CASE WHEN COUNT(*) = 1 THEN MIN(version) ELSE -1 END FROM schema_info),
          (SELECT user_version FROM pragma_user_version), (SELECT application_id FROM pragma_application_id)",
        [], |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
    ).map_err(database_error)?;
    if markers == (85, 85, SQLITE_APPLICATION_ID) || markers == (86, 86, SQLITE_APPLICATION_ID) {
        super::current_schema::validate_in_snapshot(&transaction, markers.0)?;
        return transaction.commit().map_err(database_error);
    }
    if markers != (84, 84, SQLITE_APPLICATION_ID) {
        return Err(invalid());
    }
    super::current_schema::validate_in_snapshot(&transaction, 84)?;
    install(&transaction)?;
    transaction
        .execute_batch("UPDATE schema_info SET version = 85; PRAGMA user_version = 85;")
        .map_err(database_error)?;
    super::current_schema::validate_in_snapshot(&transaction, 85)?;
    transaction.commit().map_err(database_error)
}

pub(super) fn validate(connection: &Connection) -> Result<(), ScanError> {
    for (name, sql) in VIEWS {
        if !schema_shape::schema_object_sql_matches(connection, "view", name, sql)? {
            return Err(invalid());
        }
    }
    Ok(())
}

fn invalid() -> ScanError {
    ScanError::new(
        "classification_stability_invalid",
        "Classification label selection is inconsistent",
    )
}

#[cfg(test)]
mod tests;
