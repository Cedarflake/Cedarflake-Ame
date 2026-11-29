use crate::domain::{
    MetadataInventoryComparisonStatus, MetadataInventoryComparisonUpdate,
    PersistentJournalBaseline, PersistentJournalBaselineClosingBoundary,
    PersistentJournalBaselinePhase, PersistentJournalCheckpoint,
};

use super::*;

#[test]
fn relocated_baseline_checkpoint_replaces_only_retired_generations_and_reopens() {
    let mut fixture = Fixture::new();
    let original = fixture.snapshot();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let mut previous_baseline = prepare_closing(&mut catalog, &fixture.root, "checkpoint-first");
    let mut previous_checkpoint = close(&mut catalog, &previous_baseline);
    drop(catalog);

    for generation in [2, 3] {
        relocate(&mut fixture, &format!("checkpoint-relocation-{generation}"));
        let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
        assert_eq!(fixture.root.root_generation.value(), generation);
        assert_eq!(
            checkpoint_row(&fixture)[1],
            rusqlite::types::Value::Integer(generation as i64 - 1)
        );
        assert!(
            catalog
                .load_persistent_journal_checkpoint(
                    &fixture.root.root_id,
                    fixture.root.root_generation
                )
                .unwrap()
                .is_none()
        );
        assert_retired_authority_history(&fixture, &previous_baseline);
        let baseline = prepare_closing(
            &mut catalog,
            &fixture.root,
            &format!("checkpoint-baseline-{generation}"),
        );
        drop(catalog);
        let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
        let checkpoint = close(&mut catalog, &baseline);
        assert_eq!(checkpoint.root_generation.value(), generation);
        assert!(
            !catalog
                .record_persistent_journal_empty_replay(
                    &previous_checkpoint,
                    checkpoint.updated_unix_ms,
                )
                .unwrap()
        );
        assert!(
            catalog
                .load_persistent_journal_checkpoint(
                    &previous_checkpoint.root_id,
                    previous_checkpoint.root_generation,
                )
                .is_err()
        );
        drop(catalog);

        let catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
        assert_eq!(
            catalog
                .load_persistent_journal_checkpoint(
                    &fixture.root.root_id,
                    fixture.root.root_generation,
                )
                .unwrap(),
            Some(checkpoint.clone())
        );
        assert_retired_authority_history(&fixture, &previous_baseline);
        assert_eq!(
            fixture.snapshot().assets[0].asset_id,
            original.assets[0].asset_id
        );
        previous_baseline = baseline;
        previous_checkpoint = checkpoint;
    }
}

#[test]
fn relocated_baseline_checkpoint_rolls_back_replacement_after_late_closing_failure() {
    let (fixture, baseline) = relocated_opening();
    let previous = checkpoint_row(&fixture);
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let connection = rusqlite::Connection::open(&fixture.storage.catalog_path).unwrap();
    connection
        .execute_batch(
            "CREATE TRIGGER reject_checkpoint_replacement
         BEFORE UPDATE ON library_persistent_journal_root_state
         WHEN NEW.continuity_state = 'catching_up'
         BEGIN SELECT RAISE(ABORT, 'checkpoint replacement rollback'); END;",
        )
        .unwrap();
    let error = catalog
        .capture_persistent_journal_baseline_closing_boundary(&boundary(&baseline))
        .unwrap_err();
    assert!(error.message.contains("checkpoint replacement rollback"));
    drop(catalog);
    assert_eq!(checkpoint_row(&fixture), previous);
    connection
        .execute_batch("DROP TRIGGER reject_checkpoint_replacement")
        .unwrap();
    let mut reopened = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    assert_eq!(
        reopened.load_persistent_journal_baselines().unwrap(),
        vec![baseline.clone()]
    );
    let checkpoint = close(&mut reopened, &baseline);
    drop(reopened);
    assert_eq!(
        SqliteCatalog::open(fixture.storage.catalog_path.clone())
            .unwrap()
            .load_persistent_journal_checkpoint(&fixture.root.root_id, fixture.root.root_generation)
            .unwrap(),
        Some(checkpoint)
    );
}

#[test]
fn relocated_baseline_checkpoint_rejects_unretired_and_current_generation_owners() {
    let (fixture, baseline) = relocated_opening();
    let original = checkpoint_row(&fixture);
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let connection = rusqlite::Connection::open(&fixture.storage.catalog_path).unwrap();
    for (damage, restore) in [
        (
            "UPDATE library_persistent_journal_root_state SET continuity_state = 'live_only'
             WHERE root_generation = 1",
            "UPDATE library_persistent_journal_root_state SET continuity_state = 'unavailable'
             WHERE root_generation = 1",
        ),
        (
            "UPDATE library_persistent_journal_checkpoints SET root_generation = 2",
            "UPDATE library_persistent_journal_checkpoints SET root_generation = 1",
        ),
    ] {
        connection.execute_batch(damage).unwrap();
        let retained = checkpoint_row(&fixture);
        let error = catalog
            .capture_persistent_journal_baseline_closing_boundary(&boundary(&baseline))
            .unwrap_err();
        assert_eq!(
            error.code,
            "persistent_journal_baseline_checkpoint_conflict"
        );
        assert_eq!(checkpoint_row(&fixture), retained);
        assert_eq!(
            catalog.load_persistent_journal_baselines().unwrap(),
            vec![baseline.clone()]
        );
        connection.execute_batch(restore).unwrap();
    }
    assert_eq!(checkpoint_row(&fixture), original);
    drop(catalog);
    drop(SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap());
}

fn relocated_opening() -> (Fixture, PersistentJournalBaseline) {
    let mut fixture = Fixture::new();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let original = prepare_closing(&mut catalog, &fixture.root, "retained-checkpoint");
    close(&mut catalog, &original);
    drop(catalog);
    relocate(&mut fixture, "replacement-checkpoint");
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let baseline = prepare_closing(&mut catalog, &fixture.root, "replacement-baseline");
    drop(catalog);
    (fixture, baseline)
}

fn relocate(fixture: &mut Fixture, scan_id: &str) {
    fs::rename(&fixture.original, &fixture.replacement).unwrap();
    fixture.relocate(scan_id, |_| true).unwrap();
    fixture.root = fixture.current_root();
    std::mem::swap(&mut fixture.original, &mut fixture.replacement);
}

fn prepare_closing(
    catalog: &mut SqliteCatalog,
    root: &IncrementalCatalogRoot,
    run_id: &str,
) -> PersistentJournalBaseline {
    let baseline = begin_inventory(catalog, root, run_id);
    catalog
        .record_metadata_inventory_comparisons(
            run_id,
            &[MetadataInventoryComparisonUpdate {
                relative_path: "historical.png".to_owned(),
                status: MetadataInventoryComparisonStatus::Unchanged,
                candidate_previous_relative_path: None,
            }],
            baseline.authorized_unix_ms,
        )
        .unwrap();
    assert!(
        catalog
            .metadata_inventory_is_waiting_for_closing_boundary(run_id)
            .unwrap()
    );
    baseline
}

fn boundary(baseline: &PersistentJournalBaseline) -> PersistentJournalBaselineClosingBoundary {
    PersistentJournalBaselineClosingBoundary {
        change_id: baseline.change_id,
        volume: baseline.volume.clone(),
        root_file_reference: baseline.root_file_reference.clone(),
        journal_id: baseline.journal_id,
        closing_next_usn: baseline.opening_next_usn,
        protocol_version: baseline.protocol_version,
        captured_unix_ms: baseline.authorized_unix_ms,
    }
}

fn close(
    catalog: &mut SqliteCatalog,
    baseline: &PersistentJournalBaseline,
) -> PersistentJournalCheckpoint {
    let captured = catalog
        .capture_persistent_journal_baseline_closing_boundary(&boundary(baseline))
        .unwrap();
    assert_eq!(captured.phase, PersistentJournalBaselinePhase::Replay);
    catalog
        .load_persistent_journal_checkpoint(&baseline.root_id, baseline.root_generation)
        .unwrap()
        .unwrap()
}

fn checkpoint_row(fixture: &Fixture) -> Vec<rusqlite::types::Value> {
    let connection = rusqlite::Connection::open_with_flags(
        &fixture.storage.catalog_path,
        rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY,
    )
    .unwrap();
    connection
        .query_row(
            "SELECT * FROM library_persistent_journal_checkpoints WHERE root_id = ?1",
            [&fixture.root.root_id],
            |row| {
                (0..row.as_ref().column_count())
                    .map(|index| row.get(index))
                    .collect()
            },
        )
        .unwrap()
}
