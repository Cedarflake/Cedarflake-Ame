use super::{database_error, schema_shape};
use crate::domain::ScanError;
use rusqlite::Connection;

const OBJECTS: &[(&str, &str)] = &[
    (
        "automatic_analysis",
        "CREATE TABLE automatic_analysis (
        kind TEXT PRIMARY KEY CHECK(kind IN ('exact','similar','smart','search')),
        enabled INTEGER NOT NULL CHECK(enabled IN (0,1))
    ) STRICT, WITHOUT ROWID",
    ),
    (
        "retained_duplicate_sources",
        "CREATE TABLE retained_duplicate_sources (
        source_generation INTEGER PRIMARY KEY CHECK(source_generation>0)
    ) STRICT",
    ),
];

pub(super) fn install(db: &Connection) -> Result<(), ScanError> {
    for (_, ddl) in OBJECTS {
        db.execute_batch(ddl).map_err(database_error)?;
    }
    Ok(())
}

pub(super) fn validate(db: &Connection) -> Result<(), ScanError> {
    for (name, ddl) in OBJECTS {
        if !schema_shape::schema_object_sql_matches(db, "table", name, ddl)? {
            return Err(ScanError::new(
                "automatic_analysis_schema_invalid",
                format!("Invalid analysis setting table: {name}"),
            ));
        }
    }
    Ok(())
}

#[cfg(test)]
pub(super) fn legacy(db: &Connection) {
    db.execute_batch(
        "DROP TABLE IF EXISTS retained_duplicate_sources;
        DROP TABLE IF EXISTS automatic_analysis;",
    )
    .unwrap();
}

#[test]
fn analysis_settings_upgrade_is_atomic_and_preserves_earlier_choices() {
    let (_dir, mut catalog) = crate::adapters::sqlite_catalog::organization::tests::fixture();
    let db = &mut catalog.connection;
    legacy(db);
    db.execute_batch(
        "UPDATE schema_info SET version=90; PRAGMA user_version=90;
        INSERT INTO photo_index_settings VALUES('text',0);
        CREATE TEMP TRIGGER interrupt_analysis_upgrade BEFORE UPDATE ON schema_info
        BEGIN SELECT RAISE(ABORT,'rollback'); END;",
    )
    .unwrap();
    assert!(super::initialization::initialize(db).is_err());
    assert!(validate(db).is_err());
    db.execute_batch("DROP TRIGGER interrupt_analysis_upgrade")
        .unwrap();
    super::initialization::initialize(db).unwrap();
    validate(db).unwrap();
    let text: bool = db
        .query_row(
            "SELECT enabled FROM photo_index_settings WHERE kind='text'",
            [],
            |r| r.get(0),
        )
        .unwrap();
    assert!(!text);
    db.execute_batch("DROP TABLE retained_duplicate_sources")
        .unwrap();
    assert!(super::current_schema::validate_current_schema_contract(db).is_err());
}
