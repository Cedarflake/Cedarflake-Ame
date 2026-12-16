use super::{SCHEMA_VERSION, SQLITE_APPLICATION_ID, current_schema, database_error};
use crate::domain::ScanError;
use rusqlite::{Connection, TransactionBehavior};

pub(super) fn from_supported(connection: &mut Connection, version: i64) -> Result<(), ScanError> {
    if !(83..=SCHEMA_VERSION).contains(&version) {
        return Err(unsupported());
    }
    if version == SCHEMA_VERSION {
        return Ok(());
    }
    if version < 84 {
        super::classification_display::upgrade(connection)?;
    }
    if version < 85 {
        super::classification_stability::upgrade(connection)?;
    }
    if version < 86 {
        super::classification_icons::upgrade(connection)?;
    }
    let tx = connection
        .transaction_with_behavior(TransactionBehavior::Immediate)
        .map_err(database_error)?;
    let (current, user, app): (i64, i64, i64) = tx
        .query_row(
            "SELECT (SELECT CASE WHEN COUNT(*) = 1 THEN MIN(version) ELSE -1 END FROM schema_info),
                    (SELECT user_version FROM pragma_user_version),
                    (SELECT application_id FROM pragma_application_id)",
            [],
            |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
        )
        .map_err(database_error)?;
    if !(86..=SCHEMA_VERSION).contains(&current) || current != user || app != SQLITE_APPLICATION_ID
    {
        return Err(unsupported());
    }
    current_schema::validate_in_snapshot(&tx, current)?;
    if current < 87 {
        super::template_exports::install(&tx)?;
    }
    if current < 88 {
        super::photo_index::install(&tx)?;
    }
    if current < 89 {
        super::rule_albums::install(&tx)?;
    }
    if current < 90 {
        super::people::install(&tx)?;
    }
    if current < 91 {
        super::automatic_analysis::install(&tx)?;
    }
    if current != SCHEMA_VERSION {
        tx.execute("UPDATE schema_info SET version=?1", [SCHEMA_VERSION])
            .map_err(database_error)?;
        tx.pragma_update(None, "user_version", SCHEMA_VERSION)
            .map_err(database_error)?;
        current_schema::validate_in_snapshot(&tx, SCHEMA_VERSION)?;
    }
    tx.commit().map_err(database_error)
}

pub(super) fn already_upgraded(markers: (i64, i64, i64), version: i64) -> bool {
    (version..=SCHEMA_VERSION).contains(&markers.0)
        && markers.0 == markers.1
        && markers.2 == SQLITE_APPLICATION_ID
}

pub(super) fn unsupported() -> ScanError {
    ScanError::new(
        "catalog_schema_unsupported",
        "The catalog version or schema markers are unsupported",
    )
}
