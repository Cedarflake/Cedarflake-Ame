use rusqlite::Connection;

use super::super::initialize_schema;

#[test]
fn clean_current_schema_validates_once_with_full_authority_audit() {
    let mut connection = Connection::open_in_memory().expect("clean catalog");
    initialize_schema(&mut connection).expect("create current catalog");
    connection
        .execute_batch("PRAGMA query_only = ON")
        .expect("make clean current catalog read only");

    super::reset_current_schema_validation_count();
    super::super::source_revision_contract::reset_row_audit_count();
    super::reset_current_schema_row_audit_count();
    initialize_schema(&mut connection).expect("validate clean current catalog");

    assert_eq!(super::current_schema_validation_count(), 1);
    assert_eq!(super::super::source_revision_contract::row_audit_count(), 1);
    assert!(super::current_schema_row_audit_count() > 0);
}

#[test]
fn current_change_catch_up_ddl_damage_still_fails_closed() {
    let mut connection = Connection::open_in_memory().expect("current catalog");
    initialize_schema(&mut connection).expect("create current catalog");
    connection
        .execute_batch("DROP INDEX scan_run_catch_up_lineage_evidence;")
        .expect("damage catch-up DDL");

    super::reset_current_schema_row_audit_count();
    let error = initialize_schema(&mut connection).expect_err("reject damaged current catalog");

    assert_eq!(error.code, "catalog_change_catch_up_contract_unverifiable");
    assert_eq!(super::current_schema_row_audit_count(), 0);
}

#[test]
fn transactional_validation_rejects_orphans_before_content_validation() {
    let mut connection = Connection::open_in_memory().expect("current catalog");
    initialize_schema(&mut connection).expect("create current catalog");
    connection
        .execute_batch("PRAGMA foreign_keys = OFF")
        .unwrap();

    for mutation in [
        "UPDATE classification_state SET active_rules = printf('%064d', 0)",
        "INSERT INTO classification_stopped_runs(run_id) VALUES ('missing-run')",
        "UPDATE classification_display_state SET run_id = 'missing-run'",
        "INSERT INTO classification_display_category_floors VALUES ('missing-category', 1)",
        "INSERT INTO classification_display_predictions
         VALUES ('scheme', 'digest', 7, 1234, 1, 'missing-category', 'suggested')",
        "INSERT INTO similarity_variants(evidence_id, variant, word0, word1, word2, word3)
         VALUES (1234567, 0, 1, 2, 3, 4)",
    ] {
        let transaction = connection.transaction().unwrap();
        transaction.execute_batch(mutation).unwrap();
        let error = super::validate_current_schema_contract(&transaction)
            .expect_err("reject an orphan in the shared audit");
        assert_eq!(
            error.code,
            "catalog_persistent_journal_contract_unverifiable"
        );
        transaction.rollback().unwrap();
    }
    super::validate_current_schema_contract(&connection).unwrap();
}

#[test]
fn opening_rejects_each_missing_parent_even_when_the_payload_also_fails() {
    use crate::adapters::sqlite_catalog::classification::tests::{predict, setup};
    use crate::adapters::sqlite_catalog::organization::tests::{fixture, publish};

    for mutation in [
        "UPDATE classification_predictions SET run_id = 'missing'",
        "UPDATE classification_predictions SET configuration_revision = printf('%064d', 0)",
        "INSERT INTO classification_work_items
            (created_run_id, configuration_revision, kind, source_generation, priority,
             phase, failure_count, ready_unix_ms)
         VALUES ('missing', printf('%064d', 0), 'source', 999, 1, 'done', 0, 0)",
        "UPDATE classification_display_predictions SET publication_id = -1",
        "UPDATE classification_display_predictions SET category_id = 'missing'",
        "CREATE TABLE extension_child(run TEXT REFERENCES classification_runs(run_id));
         INSERT INTO extension_child VALUES('missing')",
        "UPDATE classification_predictions SET payload = json_set(payload, '$.id', 'different');
         UPDATE classification_display_predictions SET category_id = 'missing'",
    ] {
        let (_directory, mut catalog) = fixture();
        publish(&mut catalog, "a", 'a');
        let run = setup(&mut catalog);
        predict(&mut catalog, &run, "a", "first", "drawing");
        let connection = &catalog.connection;
        super::validate_current_schema_contract(connection).unwrap();
        connection
            .pragma_update(None, "foreign_keys", false)
            .unwrap();
        connection.execute_batch(mutation).unwrap();
        let broken: bool = connection
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM pragma_foreign_key_check)",
                [],
                |row| row.get(0),
            )
            .unwrap();
        assert!(broken, "{mutation}");
        assert!(connection.is_autocommit());
        let error = super::validate_current_schema_contract(connection)
            .expect_err("a normal read cannot admit an orphan");
        assert_eq!(
            error.code, "catalog_persistent_journal_contract_unverifiable",
            "{mutation}"
        );
        let tx = connection.unchecked_transaction().unwrap();
        assert_eq!(
            super::validate_pre_live_gap_schema_contract(&tx, super::SCHEMA_VERSION)
                .expect_err("pre-repair admission requires all foreign keys")
                .code,
            error.code,
        );
    }
}
