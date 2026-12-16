use super::{database_error, schema_shape};
use crate::domain::ScanError;
use rusqlite::Connection;

const TABLE: &str = "CREATE TABLE rule_albums (
    id INTEGER PRIMARY KEY AUTOINCREMENT, revision INTEGER NOT NULL CHECK(revision>0),
    name TEXT NOT NULL CHECK(length(name) BETWEEN 1 AND 128), name_key TEXT NOT NULL UNIQUE,
    criteria TEXT NOT NULL CHECK(length(criteria) BETWEEN 2 AND 131072)
)";

pub(super) fn install(db: &Connection) -> Result<(), ScanError> {
    db.execute_batch(TABLE).map_err(database_error)
}

pub(super) fn validate(db: &Connection) -> Result<(), ScanError> {
    if !schema_shape::schema_object_sql_matches(db, "table", "rule_albums", TABLE)? {
        return Err(ScanError::new(
            "rule_album_schema_invalid",
            "Invalid saved rules table",
        ));
    }
    Ok(())
}

#[cfg(test)]
pub(super) fn legacy(db: &Connection) {
    super::people::legacy(db);
    db.execute_batch("DROP TABLE IF EXISTS rule_albums")
        .unwrap();
}

#[test]
fn rule_album_upgrade_is_atomic_and_protects_saved_searches() {
    let (_directory, mut catalog) = crate::adapters::sqlite_catalog::organization::tests::fixture();
    let db = &mut catalog.connection;
    legacy(db);
    db.execute_batch(
        "UPDATE schema_info SET version=88; PRAGMA user_version=88;
        CREATE TEMP TRIGGER fail_after_rules BEFORE UPDATE ON schema_info
        BEGIN SELECT RAISE(ABORT,'rollback');END;",
    )
    .unwrap();
    assert!(super::initialization::initialize(db).is_err());
    assert!(validate(db).is_err());
    db.execute_batch("DROP TRIGGER fail_after_rules").unwrap();
    super::initialization::initialize(db).unwrap();
    validate(db).unwrap();
    db.execute_batch("ALTER TABLE rule_albums RENAME TO displaced_rules")
        .unwrap();
    assert!(super::current_schema::validate_current_schema_contract(db).is_err());
}
