use super::*;

use crate::adapters::sqlite_catalog::classification::tests::{predict, setup};
use crate::adapters::sqlite_catalog::organization::tests::{fixture, publish};

fn visible_prediction(connection: &Connection) -> (i64, String) {
    connection
        .query_row(
            "SELECT publication_id, category_id FROM classification_display_projection
         ORDER BY publication_id DESC LIMIT 1",
            [],
            |row| Ok((row.get(0)?, row.get(1)?)),
        )
        .unwrap()
}

fn display_pointer(connection: &Connection) -> (i64, String, i64) {
    connection.query_row(
        "SELECT publication_id, category_id, generation FROM classification_display_predictions",
        [],
        |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
    ).unwrap()
}

fn prediction_records(connection: &Connection) -> Vec<(i64, String)> {
    connection.prepare(
        "SELECT publication_id, payload FROM classification_predictions ORDER BY publication_id",
    ).unwrap().query_map([], |row| Ok((row.get(0)?, row.get(1)?))).unwrap()
        .collect::<Result<Vec<_>, _>>().unwrap()
}

#[test]
fn upgrade_preserves_the_latest_visible_prediction_over_a_different_retained_pointer() {
    for reverse_scan_order in [false, true] {
        let (_directory, mut catalog) = fixture();
        publish(&mut catalog, "a", 'a');
        let run = setup(&mut catalog);
        predict(&mut catalog, &run, "a", "retained", "drawing");
        predict(&mut catalog, &run, "a", "earlier-current", "drawing");
        predict(&mut catalog, &run, "a", "latest-current", "photo");
        let connection = &mut catalog.connection;
        super::super::restore_legacy_icon_schema(connection);
        let records = prediction_records(connection);
        assert_eq!(records.len(), 3);
        let retained_publication = records[0].0;
        let latest_publication = records[2].0;
        connection
            .execute_batch(
                "DROP VIEW classification_display_projection;
             DROP VIEW classification_current_display_projection;
             DROP VIEW classification_retained_display_projection;
             DROP TABLE classification_display_predictions;
             DROP TABLE classification_display_category_floors;
             DROP TABLE classification_display_state;",
            )
            .unwrap();
        super::super::classification_display::create(connection).unwrap();
        connection
            .execute_batch("UPDATE schema_info SET version = 84; PRAGMA user_version = 84;")
            .unwrap();
        connection
            .execute(
                "UPDATE classification_display_predictions
             SET publication_id = ?1, category_id = 'drawing'",
                [retained_publication],
            )
            .unwrap();
        connection
            .pragma_update(None, "reverse_unordered_selects", reverse_scan_order)
            .unwrap();
        let original_pointer = display_pointer(connection);
        let revision: i64 = connection
            .query_row("SELECT revision FROM catalog_state", [], |row| row.get(0))
            .unwrap();
        assert_eq!(original_pointer.0, retained_publication);
        assert_eq!(original_pointer.1, "drawing");
        assert_eq!(
            visible_prediction(connection),
            (latest_publication, "photo".to_owned())
        );

        connection
            .execute_batch(
                "CREATE TEMP TRIGGER reject_data_upgrade BEFORE UPDATE ON schema_info
             BEGIN SELECT RAISE(ABORT, 'injected migration failure'); END;",
            )
            .unwrap();
        assert!(upgrade(connection).is_err());
        assert_eq!(display_pointer(connection), original_pointer);
        super::super::classification_display::validate(connection).unwrap();
        connection
            .execute_batch("DROP TRIGGER reject_data_upgrade;")
            .unwrap();

        let expected = (latest_publication, "photo".to_owned(), original_pointer.2);
        for _ in 0..2 {
            upgrade(connection).unwrap();
            assert_eq!(
                visible_prediction(connection),
                (latest_publication, "photo".to_owned())
            );
            assert_eq!(display_pointer(connection), expected);
            assert_eq!(prediction_records(connection), records);
            assert_eq!(
                connection
                    .query_row("SELECT revision FROM catalog_state", [], |row| row
                        .get::<_, i64>(0),)
                    .unwrap(),
                revision
            );
        }
    }
}

#[test]
fn upgrade_is_atomic_preserves_catalog_revision_and_rejects_malformed_input() {
    let mut connection = Connection::open_in_memory().unwrap();
    connection
        .execute_batch(include_str!("../initialization.sql"))
        .unwrap();
    super::super::classification_display::create(&connection).unwrap();
    connection.execute_batch("UPDATE schema_info SET version=84; PRAGMA user_version=84; UPDATE catalog_state SET revision=37;").unwrap();
    connection
        .pragma_update(None, "application_id", SQLITE_APPLICATION_ID)
        .unwrap();
    connection.execute_batch("CREATE TEMP TRIGGER reject_upgrade BEFORE UPDATE ON schema_info BEGIN SELECT RAISE(ABORT, 'injected failure'); END;").unwrap();
    assert!(upgrade(&mut connection).is_err());
    super::super::classification_display::validate(&connection).unwrap();
    assert_eq!(
        connection
            .query_row("PRAGMA user_version", [], |r| r.get::<_, i64>(0))
            .unwrap(),
        84
    );
    connection
        .execute_batch("DROP TRIGGER reject_upgrade;")
        .unwrap();
    upgrade(&mut connection).unwrap();
    upgrade(&mut connection).unwrap();
    assert_eq!(
        connection
            .query_row("PRAGMA user_version", [], |r| r.get::<_, i64>(0))
            .unwrap(),
        85
    );
    assert_eq!(
        connection
            .query_row("SELECT revision FROM catalog_state", [], |r| r
                .get::<_, i64>(0))
            .unwrap(),
        37
    );
    connection
        .execute_batch("DROP VIEW classification_retained_display_projection;")
        .unwrap();
    assert!(upgrade(&mut connection).is_err());
}
