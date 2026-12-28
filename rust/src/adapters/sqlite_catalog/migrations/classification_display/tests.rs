use crate::adapters::sqlite_catalog::classification::tests::{predict, setup};
use crate::adapters::sqlite_catalog::organization::tests::{fixture, publish};

use super::*;

fn previous_catalog() -> Connection {
    let connection = Connection::open_in_memory().unwrap();
    connection
        .execute_batch("PRAGMA foreign_keys = ON;")
        .unwrap();
    connection
        .execute_batch(include_str!("../initialization.sql"))
        .unwrap();
    connection
        .pragma_update(None, "application_id", SQLITE_APPLICATION_ID)
        .unwrap();
    connection.pragma_update(None, "user_version", 83).unwrap();
    connection
}

fn version(connection: &Connection) -> i64 {
    connection
        .query_row("SELECT version FROM schema_info", [], |row| row.get(0))
        .unwrap()
}

fn display_objects(connection: &Connection) -> i64 {
    connection
        .query_row(
            "SELECT COUNT(*) FROM sqlite_schema WHERE name LIKE 'classification_display_%'
              OR name IN ('classification_current_display_projection', 'classification_retained_display_projection')",
            [],
            |row| row.get(0),
        )
        .unwrap()
}

#[test]
fn display_upgrade_rolls_back_ddl_and_version_on_failure_and_retries_atomically() {
    let mut connection = previous_catalog();
    connection
        .execute_batch(
            "UPDATE catalog_state SET revision = 37;
         CREATE TEMP TRIGGER reject_upgrade BEFORE UPDATE ON schema_info
         BEGIN SELECT RAISE(ABORT, 'injected upgrade failure'); END;",
        )
        .unwrap();
    assert!(upgrade(&mut connection).is_err());
    assert_eq!(version(&connection), 83);
    assert_eq!(display_objects(&connection), 0);
    connection
        .execute_batch("DROP TRIGGER reject_upgrade;")
        .unwrap();
    upgrade(&mut connection).unwrap();
    upgrade(&mut connection).unwrap();
    assert_eq!(version(&connection), 84);
    assert_eq!(display_objects(&connection), 6);
    assert_eq!(
        connection
            .query_row("SELECT revision FROM catalog_state", [], |row| row
                .get::<_, i64>(0))
            .unwrap(),
        37
    );
    validate(&connection).unwrap();
    validate_content_rows(&connection).unwrap();
}

#[test]
fn display_upgrade_rejects_malformed_previous_schema_without_partial_repair() {
    let mut connection = previous_catalog();
    connection
        .execute_batch("DROP INDEX classification_predictions_content;")
        .unwrap();
    assert!(upgrade(&mut connection).is_err());
    assert_eq!(version(&connection), 83);
    assert_eq!(display_objects(&connection), 0);
    assert_eq!(
        connection
            .query_row("PRAGMA user_version", [], |row| row.get::<_, i64>(0))
            .unwrap(),
        83
    );
}

#[test]
fn display_uses_the_projection_score_precision_and_binary_tie_break() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let run = setup(&mut catalog);
    predict(&mut catalog, &run, "a", "first", "drawing");
    let connection = &catalog.connection;
    validate_content_rows(connection).unwrap();

    // These different SQLite scores round to the same f32 in the model.
    connection.execute_batch(
        "UPDATE classification_predictions SET payload = json_set(payload,
           '$.initial.categories[0].similarity', 0.5, '$.initial.categories[1].similarity', 0.50000001);",
    ).unwrap();
    assert_eq!(
        validate_content_rows(connection).unwrap_err().code,
        "classification_display_invalid"
    );
    connection
        .execute_batch("UPDATE classification_display_predictions SET category_id = 'photo'")
        .unwrap();
    validate_content_rows(connection).unwrap();
    connection
        .execute_batch(
            "UPDATE classification_predictions SET payload = json_set(payload,
           '$.initial.categories[1].similarity', 0.5)",
        )
        .unwrap();
    assert_eq!(
        validate_content_rows(connection).unwrap_err().code,
        "classification_display_invalid"
    );
    connection
        .execute_batch("UPDATE classification_display_predictions SET category_id = 'drawing'")
        .unwrap();
    validate_content_rows(connection).unwrap();
}

#[test]
fn only_current_display_rows_need_a_compatible_origin_but_all_require_evidence() {
    let (_directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    let run = setup(&mut catalog);
    predict(&mut catalog, &run, "a", "first", "drawing");
    let connection = &catalog.connection;
    connection.execute_batch(
        "INSERT INTO classification_runs
         SELECT 'alternate', primary_rules, configuration_revision, json_set(payload, '$.id', 'alternate')
         FROM classification_runs WHERE run_id = 'run';
         UPDATE classification_display_state SET run_id = 'alternate';",
    ).unwrap();
    validate_content_rows(connection).unwrap();

    for mutation in [
        "UPDATE classification_display_state SET run_id = NULL",
        "UPDATE classification_runs SET payload = json_set(payload, '$.text_pipeline[0]', 42)
         WHERE run_id = 'alternate'",
    ] {
        let transaction = connection.unchecked_transaction().unwrap();
        transaction.execute_batch(mutation).unwrap();
        assert_eq!(
            validate_content_rows(&transaction).unwrap_err().code,
            "classification_display_invalid"
        );
        transaction
            .execute_batch("UPDATE classification_display_state SET generation = generation + 1")
            .unwrap();
        validate_content_rows(&transaction).unwrap();
        transaction
            .execute_batch("UPDATE classification_display_predictions SET review = 'suggested'")
            .unwrap();
        assert_eq!(
            validate_content_rows(&transaction).unwrap_err().code,
            "classification_display_invalid"
        );
        transaction.rollback().unwrap();
    }
}
