use rusqlite::{Connection, TransactionBehavior};

use crate::domain::ScanError;
use crate::domain::organization::OrganizationAlbumIcon;

use super::{SQLITE_APPLICATION_ID, database_error, schema_shape};

fn schema() -> String {
    format!(
        "CREATE TABLE classification_category_icons (
           category_id TEXT PRIMARY KEY NOT NULL REFERENCES classification_categories(category_id) ON DELETE CASCADE,
           icon TEXT NOT NULL CHECK(icon IN ({}))
         ) STRICT",
        super::album_icons::ICON_CHOICES
    )
}

pub(super) fn install(connection: &Connection) -> Result<(), ScanError> {
    super::album_icons::expand_choices(connection)?;
    connection.execute_batch(&schema()).map_err(database_error)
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
    if super::upgrade::already_upgraded(markers, 86) {
        super::current_schema::validate_in_snapshot(&transaction, markers.0)?;
        return transaction.commit().map_err(database_error);
    }
    if markers != (85, 85, SQLITE_APPLICATION_ID) {
        return Err(invalid());
    }
    super::current_schema::validate_in_snapshot(&transaction, 85)?;
    install(&transaction)?;
    transaction
        .execute_batch("UPDATE schema_info SET version = 86; PRAGMA user_version = 86;")
        .map_err(database_error)?;
    super::current_schema::validate_in_snapshot(&transaction, 86)?;
    transaction.commit().map_err(database_error)
}

pub(super) fn validate(connection: &Connection) -> Result<(), ScanError> {
    if !schema_shape::schema_object_sql_matches(
        connection,
        "table",
        "classification_category_icons",
        &schema(),
    )? {
        return Err(invalid());
    }
    Ok(())
}

pub(super) fn validate_rows(connection: &Connection) -> Result<(), ScanError> {
    let mut statement = connection
        .prepare("SELECT DISTINCT icon FROM classification_category_icons")
        .map_err(database_error)?;
    let rows = statement
        .query_map([], |row| row.get::<_, String>(0))
        .map_err(database_error)?;
    for row in rows {
        if OrganizationAlbumIcon::from_stored(&row.map_err(database_error)?).is_none() {
            return Err(invalid());
        }
    }
    Ok(())
}

fn invalid() -> ScanError {
    ScanError::new(
        "classification_icons_invalid",
        "Classification category icons are inconsistent",
    )
}

#[cfg(test)]
pub(super) mod tests;
