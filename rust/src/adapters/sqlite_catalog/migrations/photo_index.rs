use super::{database_error, schema_shape};
use crate::domain::ScanError;
use rusqlite::Connection;

const OBJECTS: &[(&str, &str, &str)] = &[
    (
        "table",
        "photo_index_settings",
        "CREATE TABLE photo_index_settings (
        kind TEXT PRIMARY KEY NOT NULL,
        enabled INTEGER NOT NULL CHECK(enabled IN (0,1))
    ) WITHOUT ROWID",
    ),
    (
        "table",
        "photo_observations",
        "CREATE TABLE photo_observations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        pipeline TEXT NOT NULL,
        run_id TEXT NOT NULL,
        asset_id TEXT NOT NULL,
        location_id TEXT NOT NULL,
        source_generation INTEGER NOT NULL,
        payload TEXT CHECK(length(payload) BETWEEN 1 AND 131072),
        search_text TEXT NOT NULL CHECK(length(search_text)<=65536),
        issue TEXT,
        CHECK((payload IS NULL)=(issue IS NOT NULL)),
        UNIQUE(kind,pipeline,location_id,source_generation,asset_id)
    )",
    ),
    (
        "table",
        "photo_text_terms",
        "CREATE VIRTUAL TABLE photo_text_terms USING fts5(
        search_text, tokenize='trigram', content='', contentless_delete=1, detail=none
    )",
    ),
    (
        "trigger",
        "photo_text_insert",
        "CREATE TRIGGER photo_text_insert AFTER INSERT ON photo_observations
    WHEN NEW.kind='text' AND NEW.search_text<>''
    BEGIN INSERT INTO photo_text_terms(rowid,search_text) VALUES(NEW.id, NEW.search_text); END",
    ),
    (
        "trigger",
        "photo_text_delete",
        "CREATE TRIGGER photo_text_delete AFTER DELETE ON photo_observations
    WHEN OLD.kind='text' AND OLD.search_text<>''
    BEGIN DELETE FROM photo_text_terms WHERE rowid=OLD.id; END",
    ),
];

pub(super) fn install(db: &Connection) -> Result<(), ScanError> {
    for (_, _, sql) in OBJECTS {
        db.execute_batch(sql).map_err(database_error)?;
    }
    Ok(())
}

pub(super) fn validate(db: &Connection) -> Result<(), ScanError> {
    for (kind, name, sql) in OBJECTS {
        if !schema_shape::schema_object_sql_matches(db, kind, name, sql)? {
            return Err(ScanError::new(
                "photo_index_schema_invalid",
                format!("Invalid photo index object: {name}"),
            ));
        }
    }
    Ok(())
}

#[cfg(test)]
pub(super) fn legacy(db: &Connection) {
    super::rule_albums::legacy(db);
    db.execute_batch(
        "DROP TABLE IF EXISTS photo_observations;
        DROP TABLE IF EXISTS photo_text_terms; DROP TABLE IF EXISTS photo_index_settings;",
    )
    .unwrap();
}

#[test]
fn photo_index_upgrade_keeps_catalog_and_refuses_a_damaged_search_trigger() {
    let (_directory, mut catalog) = crate::adapters::sqlite_catalog::organization::tests::fixture();
    let db = &mut catalog.connection;
    legacy(db);
    db.execute_batch(
        "UPDATE catalog_state SET revision=47;
        UPDATE schema_info SET version=87; PRAGMA user_version=87;
        CREATE TEMP TRIGGER reject_index BEFORE UPDATE ON schema_info
        BEGIN SELECT RAISE(ABORT,'rollback');END;",
    )
    .unwrap();
    assert!(super::initialization::initialize(db).is_err());
    assert!(validate(db).is_err());
    db.execute_batch("DROP TRIGGER reject_index").unwrap();
    super::initialization::initialize(db).unwrap();
    validate(db).unwrap();
    let revision: i64 = db
        .query_row("SELECT revision FROM catalog_state", [], |row| row.get(0))
        .unwrap();
    assert_eq!(revision, 47);
    db.execute_batch("DROP TRIGGER photo_text_insert").unwrap();
    assert!(validate(db).is_err());
}
