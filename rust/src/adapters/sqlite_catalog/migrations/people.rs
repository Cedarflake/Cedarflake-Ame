use super::{database_error, schema_shape};
use crate::domain::ScanError;
use rusqlite::Connection;

const OBJECTS: &[(&str, &str, &str)] = &[
    (
        "table",
        "people_groups",
        "CREATE TABLE people_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pipeline TEXT NOT NULL,
        revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
        name TEXT NOT NULL DEFAULT '' CHECK(length(name)<=128),
        prototype BLOB NOT NULL CHECK(length(prototype)=512)
    )",
    ),
    (
        "table",
        "people_bands",
        "CREATE TABLE people_bands (
        code INTEGER NOT NULL CHECK(code BETWEEN 0 AND 4095),
        person_id INTEGER NOT NULL REFERENCES people_groups(id) ON DELETE CASCADE,
        PRIMARY KEY(code,person_id)
    ) WITHOUT ROWID",
    ),
    (
        "index",
        "people_bands_person",
        "CREATE INDEX people_bands_person ON people_bands(person_id)",
    ),
    (
        "table",
        "people_members",
        "CREATE TABLE people_members (
        person_id INTEGER NOT NULL REFERENCES people_groups(id) ON DELETE CASCADE,
        observation_id INTEGER NOT NULL REFERENCES photo_observations(id) ON DELETE CASCADE,
        x0 REAL NOT NULL, y0 REAL NOT NULL, x1 REAL NOT NULL, y1 REAL NOT NULL,
        confidence REAL NOT NULL CHECK(confidence BETWEEN 0 AND 1),
        CHECK(0<=x0 AND x0<x1 AND x1<=1 AND 0<=y0 AND y0<y1 AND y1<=1),
        PRIMARY KEY(person_id,observation_id)
    ) WITHOUT ROWID",
    ),
    (
        "index",
        "people_members_observation",
        "CREATE INDEX people_members_observation ON people_members(observation_id)",
    ),
    (
        "trigger",
        "people_retire_anonymous",
        "CREATE TRIGGER people_retire_anonymous AFTER DELETE ON people_members
     WHEN NOT EXISTS (SELECT 1 FROM people_members WHERE person_id=OLD.person_id)
     BEGIN DELETE FROM people_groups WHERE id=OLD.person_id AND name=''; END",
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
                "people_schema_invalid",
                format!("Invalid person album object: {name}"),
            ));
        }
    }
    Ok(())
}

#[cfg(test)]
pub(super) fn legacy(db: &Connection) {
    super::automatic_analysis::legacy(db);
    db.execute_batch(
        "DROP TABLE IF EXISTS people_members;
        DROP TABLE IF EXISTS people_bands;
        DROP TABLE IF EXISTS people_groups;",
    )
    .unwrap();
}

#[test]
fn people_upgrade_is_atomic_preserves_other_indexes_and_rejects_partial_schema() {
    let (_directory, mut catalog) = crate::adapters::sqlite_catalog::organization::tests::fixture();
    let db = &mut catalog.connection;
    legacy(db);
    db.execute_batch(
        "UPDATE schema_info SET version=89; PRAGMA user_version=89;
        INSERT INTO photo_index_settings VALUES('text',1);
        CREATE TEMP TRIGGER fail_after_people BEFORE UPDATE ON schema_info
        BEGIN SELECT RAISE(ABORT,'rollback'); END;",
    )
    .unwrap();
    assert!(super::initialization::initialize(db).is_err());
    assert!(validate(db).is_err());
    db.execute_batch("DROP TRIGGER fail_after_people").unwrap();
    super::initialization::initialize(db).unwrap();
    validate(db).unwrap();
    let active: Vec<String> = db
        .prepare("SELECT kind FROM photo_index_settings WHERE enabled=1")
        .unwrap()
        .query_map([], |r| r.get(0))
        .unwrap()
        .collect::<Result<_, _>>()
        .unwrap();
    assert_eq!(active, ["text"]);
    db.execute_batch("DROP INDEX people_members_observation")
        .unwrap();
    assert!(super::current_schema::validate_current_schema_contract(db).is_err());
}
