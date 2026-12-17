use super::{database_error, file_operation_exports};
use crate::domain::ScanError;
use rusqlite::Connection;

pub(super) fn schema() -> String {
    super::album_year_exports::batches_schema().replace("'album_year'", "'album_year', 'template'")
}

pub(super) fn install(connection: &Connection) -> Result<(), ScanError> {
    rebuild(connection, &schema())
}

fn rebuild(connection: &Connection, batches: &str) -> Result<(), ScanError> {
    // Both the parent and its FK-backed skips carry immutable history. Copy their exact IDs
    // inside the migration transaction before reinstating the retention triggers.
    connection
        .execute_batch(
            "CREATE TEMP TABLE retained_ame_exports AS SELECT * FROM file_operation_exports;
         CREATE TEMP TABLE retained_ame_skips AS SELECT * FROM file_operation_export_skips;
         DROP TABLE file_operation_export_skips;
         DROP TABLE file_operation_exports;",
        )
        .map_err(database_error)?;
    connection.execute_batch(batches).map_err(database_error)?;
    for (_, _, sql) in file_operation_exports::OBJECTS.iter().skip(1) {
        connection.execute_batch(sql).map_err(database_error)?;
    }
    connection
        .execute_batch(
            "INSERT INTO file_operation_exports SELECT * FROM temp.retained_ame_exports;
         INSERT INTO file_operation_export_skips SELECT * FROM temp.retained_ame_skips;
         DROP TABLE temp.retained_ame_exports;
         DROP TABLE temp.retained_ame_skips;",
        )
        .map_err(database_error)
}

#[cfg(test)]
pub(super) fn legacy(connection: &Connection) {
    super::photo_index::legacy(connection);
    rebuild(connection, &super::album_year_exports::batches_schema()).unwrap();
}

#[test]
fn upgrade_preserves_export_authority_skips_and_rollback() {
    let (_directory, mut catalog) = crate::adapters::sqlite_catalog::organization::tests::fixture();
    let db = &mut catalog.connection;
    legacy(db);
    db.execute_batch("UPDATE schema_info SET version=86; PRAGMA user_version=86;
       INSERT INTO file_operation_exports(id,batch_id,authorized_unix_ms,action,rule,selected_files,
       root_path,identity_scheme,identity_value) VALUES(18,'preserved',1,'copy','album_year',1,'images','id','test');
       INSERT INTO file_operation_export_skips VALUES ('preserved',1,'a.jpg','reason');
       CREATE TEMP TRIGGER simulate_failure BEFORE UPDATE ON schema_info
       BEGIN SELECT RAISE(ABORT, 'rollback'); END;").unwrap();
    assert!(super::initialization::initialize(db).is_err());
    file_operation_exports::validate(db, 86).unwrap();
    db.execute_batch("DROP TRIGGER simulate_failure").unwrap();
    for _ in 0..2 {
        super::initialization::initialize(db).unwrap();
        let preserved: (i64, String) = db
            .query_row(
                "SELECT id, reason FROM file_operation_exports
                 JOIN file_operation_export_skips USING(batch_id) WHERE rule = 'album_year'",
                [],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .unwrap();
        assert_eq!(preserved, (18, "reason".into()));
        assert!(
            db.execute("DELETE FROM file_operation_export_skips", [])
                .is_err()
        );
        assert!(
            db.execute("UPDATE file_operation_exports SET rule='template'", [])
                .is_err()
        );
    }
}
