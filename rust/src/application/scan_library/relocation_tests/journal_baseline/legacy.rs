use rusqlite::Connection;

use super::*;

fn legacy_catalog() -> (Fixture, crate::domain::PersistentJournalBaseline) {
    let fixture = Fixture::new();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let baseline = begin_inventory(&mut catalog, &fixture.root, "legacy-baseline");
    drop(catalog);
    let connection = Connection::open(&fixture.storage.catalog_path).unwrap();
    connection
        .execute_batch(
            "CREATE TEMP TABLE legacy_run AS SELECT * FROM library_metadata_inventory_runs;
         CREATE TEMP TABLE legacy_baseline AS SELECT * FROM library_persistent_journal_baselines;
         CREATE TEMP TABLE legacy_entries AS SELECT * FROM library_metadata_inventory_entries;
         CREATE TEMP TABLE legacy_frontier AS SELECT * FROM library_metadata_inventory_frontier;",
        )
        .unwrap();
    fs::rename(&fixture.original, &fixture.replacement).unwrap();
    fixture.relocate("relocated-legacy", |_| true).unwrap();
    // Replay the committed Beta 1 residue after a successful namespace replacement.
    connection
        .execute_batch(
            "PRAGMA foreign_keys = ON;
         BEGIN IMMEDIATE;
         UPDATE library_recovery_authorities SET retired_unix_ms = NULL
           WHERE run_id = 'legacy-baseline';
         INSERT INTO library_metadata_inventory_runs SELECT * FROM legacy_run;
         INSERT INTO library_metadata_inventory_entries SELECT * FROM legacy_entries;
         INSERT INTO library_metadata_inventory_frontier SELECT * FROM legacy_frontier;
         UPDATE library_metadata_inventory_runs SET status = 'superseded', absence_authority = 0,
           last_issue_code = 'metadata_inventory_newer_epoch',
           last_issue_message = 'A newer metadata inventory superseded this run'
           WHERE id = 'legacy-baseline';
         INSERT INTO library_persistent_journal_baselines SELECT * FROM legacy_baseline;
         COMMIT;",
        )
        .unwrap();
    (fixture, baseline)
}

#[test]
fn beta1_relocated_inventory_recovery_preserves_published_catalog_and_history() {
    let (fixture, baseline) = legacy_catalog();
    let catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    assert!(
        catalog
            .load_metadata_inventory_run("legacy-baseline")
            .unwrap()
            .is_none()
    );
    let retired = assert_retired_authority_history(&fixture, &baseline);
    assert!(
        catalog
            .load_persistent_journal_baselines()
            .unwrap()
            .is_empty()
    );
    drop(catalog);
    let published = fixture.snapshot();
    assert_eq!(published.roots.len(), 1);
    assert_eq!(published.assets.len(), 1);
    assert_eq!(
        fixture.current_root().active_scan_id.as_deref(),
        Some("relocated-legacy")
    );
    assert_eq!(
        fs::read(&published.assets[0].absolute_path).unwrap(),
        fs::read(fixture.replacement.join("historical.png")).unwrap()
    );
    drop(SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap());
    assert_eq!(
        assert_retired_authority_history(&fixture, &baseline),
        retired
    );
}

#[test]
fn beta1_relocated_inventory_recovery_requires_retired_work_and_valid_payload() {
    for corruption in [
        "UPDATE library_change_queue SET status = 'pending' WHERE id IN
           (SELECT change_id FROM library_recovery_authorities WHERE run_id = 'legacy-baseline')",
        "UPDATE library_metadata_inventory_entries SET staged_page_index = 999 WHERE run_id = 'legacy-baseline'",
    ] {
        let (fixture, _) = legacy_catalog();
        let connection = Connection::open(&fixture.storage.catalog_path).unwrap();
        connection.execute_batch(corruption).unwrap();
        assert!(SqliteCatalog::open(fixture.storage.catalog_path.clone()).is_err());
        let retained: (i64, i64, i64) = connection
            .query_row(
                "SELECT
               (SELECT COUNT(*) FROM library_metadata_inventory_runs WHERE id = 'legacy-baseline'),
               (SELECT COUNT(*) FROM library_persistent_journal_baselines),
               (SELECT COUNT(*) FROM library_recovery_authorities
                WHERE run_id = 'legacy-baseline' AND retired_unix_ms IS NULL)",
                [],
                |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
            )
            .unwrap();
        assert_eq!(retained, (1, 1, 1));
    }
}

#[test]
fn beta1_relocated_inventory_recovery_rolls_back_cleanup_if_authority_retirement_fails() {
    let (fixture, _) = legacy_catalog();
    let connection = Connection::open(&fixture.storage.catalog_path).unwrap();
    connection
        .execute_batch(
            "CREATE TRIGGER abort_replaced_inventory_retirement
         BEFORE UPDATE OF retired_unix_ms ON library_recovery_authorities
         WHEN NEW.run_id = 'legacy-baseline' AND NEW.retired_unix_ms IS NOT NULL
         BEGIN SELECT RAISE(ABORT, 'injected inventory retirement failure'); END;",
        )
        .unwrap();
    let error = match SqliteCatalog::open(fixture.storage.catalog_path.clone()) {
        Ok(_) => panic!("injected authority retirement failure must reject catalog open"),
        Err(error) => error,
    };
    assert!(
        error
            .message
            .contains("injected inventory retirement failure")
    );
    let retained: (i64, i64, i64) = connection
        .query_row(
            "SELECT
           (SELECT COUNT(*) FROM library_metadata_inventory_runs WHERE id = 'legacy-baseline'),
           (SELECT COUNT(*) FROM library_persistent_journal_baselines),
           (SELECT COUNT(*) FROM library_recovery_authorities
            WHERE run_id = 'legacy-baseline' AND retired_unix_ms IS NULL)",
            [],
            |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
        )
        .unwrap();
    assert_eq!(retained, (1, 1, 1));
    connection
        .execute_batch("DROP TRIGGER abort_replaced_inventory_retirement;")
        .unwrap();
    drop(connection);
    drop(SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap());
    drop(SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap());
}
