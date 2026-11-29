use crate::domain::{
    PersistentJournalFailure, PersistentJournalRootFailure, PersistentJournalRootFailureKind,
};

use super::*;

#[test]
fn baseline_fallback_preserves_the_leased_inventory_and_completes_after_reopen() {
    let (mut fixture, change_id, root) = replaying_inventory("fallback-replay");
    let previous_location = fixture
        .location("retained.png")
        .expect("published location");
    let original_bytes = fs::read(fixture.source.path().join("retained.png")).unwrap();
    let lease = lease(&mut fixture, 1_210);
    assert_eq!(lease.change.id, change_id);
    assert_eq!(
        lease.change.intent.origin,
        LibraryChangeOrigin::ConsistencyAudit
    );
    let run = fixture
        .catalog
        .load_metadata_inventory_run("fallback-replay")
        .unwrap();
    let control = control_state(&fixture, change_id);
    let checkpoint = load_checkpoint(&fixture);

    assert_eq!(admit(&mut fixture, 1_220).unwrap(), Some(change_id));
    assert_eq!(
        fixture
            .catalog
            .load_metadata_inventory_run("fallback-replay")
            .unwrap(),
        run
    );
    let promoted = control_state(&fixture, change_id);
    assert_eq!(promoted.0, "metadata_inventory");
    assert_eq!(
        (promoted.1, promoted.2, promoted.3),
        (control.1, control.2, control.3)
    );
    assert_eq!(
        fixture
            .catalog
            .load_metadata_inventory_recovery_authority(change_id)
            .unwrap()
            .expect("original authority")
            .reason,
        LibraryRecoveryAuthorityReason::ExistingRootBaseline
    );
    assert_eq!(
        load_checkpoint(&fixture).next_unread_usn,
        checkpoint.next_unread_usn
    );
    assert_eq!(
        load_checkpoint(&fixture).captured_exclusive_end,
        checkpoint.captured_exclusive_end
    );
    assert_eq!(
        load_checkpoint(&fixture).continuity,
        PersistentJournalContinuityState::LiveOnly
    );
    let path = fixture._storage.path().join("catalog.sqlite3");
    fixture.catalog = SqliteCatalog::open(path.clone()).expect("reopen admitted fallback");

    // The worker's lease was captured before promotion and still owns the same inventory.
    let completed = process_leased_metadata_inventory_change(
        &mut fixture.catalog,
        &root,
        &lease,
        1_230,
        4_096,
        queue_policy(),
        &AtomicBool::new(false),
    )
    .expect("finish retained inventory without journal replay");
    assert!(completed.inventory.is_complete);
    assert_eq!(completed.incremental.completed_count, 1);
    assert_eq!(completed.incremental.retried_count, 0);
    fixture.catalog = SqliteCatalog::open(path).expect("reopen completed fallback");
    let completed_run = fixture
        .catalog
        .load_metadata_inventory_run("fallback-replay")
        .unwrap()
        .expect("completed inventory");
    assert_eq!(completed_run.status, MetadataInventoryRunStatus::Completed);
    assert!(completed_run.enumeration_complete && completed_run.absence_authority);
    assert!(
        fixture
            .catalog
            .load_metadata_inventory_recovery_authority(change_id)
            .unwrap()
            .expect("retired authority")
            .retired_unix_ms
            .is_some()
    );
    assert_eq!(
        load_checkpoint(&fixture).next_unread_usn,
        checkpoint.next_unread_usn
    );
    assert_eq!(
        load_checkpoint(&fixture).continuity,
        PersistentJournalContinuityState::LiveOnly
    );
    let location = fixture
        .location("retained.png")
        .expect("retained published location");
    assert_eq!(location.asset_id, previous_location.asset_id);
    assert_eq!(
        location.source_generation,
        previous_location.source_generation
    );
    assert_eq!(
        fs::read(fixture.source.path().join("retained.png")).unwrap(),
        original_bytes
    );
}

#[test]
fn baseline_fallback_admission_failure_restores_origin_lease_and_journal_state() {
    let (mut fixture, change_id, _) = replaying_inventory("fallback-rollback");
    let lease = lease(&mut fixture, 1_210);
    let control = control_state(&fixture, change_id);
    let checkpoint = load_checkpoint(&fixture);
    let capabilities = fixture
        .catalog
        .load_persistent_journal_capabilities()
        .unwrap();
    let run = fixture
        .catalog
        .load_metadata_inventory_run("fallback-rollback")
        .unwrap();
    let connection = connection(&fixture);
    connection
        .execute_batch(
            "CREATE TRIGGER reject_baseline_fallback
         BEFORE INSERT ON library_metadata_fallbacks
         BEGIN SELECT RAISE(ABORT, 'controlled fallback admission failure'); END;",
        )
        .unwrap();

    let error = admit(&mut fixture, 1_220).expect_err("receipt failure rolls back promotion");
    assert!(
        error
            .message
            .contains("controlled fallback admission failure")
    );
    assert_eq!(control_state(&fixture, change_id), control);
    assert_eq!(load_checkpoint(&fixture), checkpoint);
    assert_eq!(
        fixture
            .catalog
            .load_persistent_journal_capabilities()
            .unwrap(),
        capabilities
    );
    assert_eq!(
        fixture
            .catalog
            .load_metadata_inventory_run("fallback-rollback")
            .unwrap(),
        run
    );
    assert_eq!(
        connection
            .query_row(
                "SELECT COUNT(*) FROM library_metadata_fallbacks",
                [],
                |row| row.get::<_, i64>(0)
            )
            .unwrap(),
        0
    );
    connection
        .execute_batch("DROP TRIGGER reject_baseline_fallback")
        .unwrap();
    drop(connection);
    assert_eq!(
        fixture
            .catalog
            .defer_library_change(change_id, lease.lease_generation, 1_230)
            .unwrap(),
        crate::domain::LibraryChangeLeaseUpdateOutcome::Applied
    );
    fixture.catalog = SqliteCatalog::open(fixture._storage.path().join("catalog.sqlite3"))
        .expect("reopen unchanged baseline");
    assert_eq!(admit(&mut fixture, 1_240).unwrap(), Some(change_id));
}

#[test]
fn baseline_fallback_does_not_promote_an_unrelated_control_origin() {
    let (mut fixture, change_id, _) = replaying_inventory("fallback-origin");
    let connection = connection(&fixture);
    connection
        .execute(
            "UPDATE library_change_queue SET origin = 'user_refresh' WHERE id = ?1",
            [i64::try_from(change_id.value()).unwrap()],
        )
        .unwrap();
    let control = control_state(&fixture, change_id);
    let checkpoint = load_checkpoint(&fixture);
    let error = admit(&mut fixture, 1_220).expect_err("unrelated origin cannot acquire fallback");
    assert!(
        error
            .message
            .contains("metadata fallback requires a failed journal and root recovery")
    );
    assert_eq!(control_state(&fixture, change_id), control);
    assert_eq!(load_checkpoint(&fixture), checkpoint);
}

#[test]
fn baseline_fallback_cannot_consume_a_pending_live_gap_as_baseline_evidence() {
    let (mut fixture, change_id, _) = replaying_inventory("fallback-live-gap");
    let baseline_lease = lease(&mut fixture, 1_210);
    fixture
        .catalog
        .enqueue_library_change_intents(
            &[LibraryChangeIntent {
                root_id: fixture.root_id.clone(),
                root_generation: LibraryRootGeneration::initial(),
                kind: LibraryChangeIntentKind::FreshnessUnknown,
                scope: LibraryChangeScope::Root,
                relative_path: String::new(),
                previous_relative_path: None,
                origin: LibraryChangeOrigin::LiveNotification,
                first_observed_unix_ms: 1_211,
                most_recent_observed_unix_ms: 1_211,
                first_sequence: 1,
                most_recent_sequence: 1,
                coalesced_observation_count: 1,
            }],
            1_211,
            queue_policy(),
        )
        .unwrap();
    let gap = fixture
        .catalog
        .lease_live_authoritative_library_change(
            &fixture.root_id,
            LibraryRootGeneration::initial(),
            1_211,
            queue_policy(),
        )
        .unwrap()
        .expect("independent live gap");
    let connection = connection(&fixture);
    // Pending journal claims require Current, so this retained claim is deliberately
    // inconsistent with replay. It must not acquire authority from the old baseline.
    connection
        .execute(
            "INSERT INTO library_live_gap_recovery_claims(
               gap_change_id, root_id, root_generation, consumer_kind,
               opening_volume_guid, opening_volume_serial, opening_root_reference_version,
               opening_root_file_reference, opening_journal_id, opening_next_usn,
               protocol_version, contract_version, created_unix_ms
             ) SELECT ?1, root_id, root_generation, 'pending_journal',
                      volume_guid, volume_serial, root_reference_version, root_file_reference,
                      journal_id, next_unread_usn, protocol_version, contract_version, 1212
               FROM library_persistent_journal_checkpoints WHERE root_id = ?2",
            rusqlite::params![
                i64::try_from(gap.change.id.value()).unwrap(),
                fixture.root_id
            ],
        )
        .unwrap();
    let control = control_state(&fixture, change_id);
    let live_control = control_state(&fixture, gap.change.id);
    let checkpoint = load_checkpoint(&fixture);

    let error = admit(&mut fixture, 1_220).expect_err("live gap requires independent authority");
    assert_eq!(error.code, "live_gap_recovery_authority_invalid");
    assert_eq!(control_state(&fixture, change_id), control);
    assert_eq!(control_state(&fixture, gap.change.id), live_control);
    assert_eq!(load_checkpoint(&fixture), checkpoint);
    let retained: (String, Option<i64>, Option<i64>, i64) = connection
        .query_row(
            "SELECT consumer_kind, recovery_change_id, consumed_unix_ms,
                    (SELECT COUNT(*) FROM library_metadata_fallbacks)
             FROM library_live_gap_recovery_claims WHERE gap_change_id = ?1",
            [i64::try_from(gap.change.id.value()).unwrap()],
            |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?, row.get(3)?)),
        )
        .unwrap();
    assert_eq!(retained, ("pending_journal".to_owned(), None, None, 0));
    assert_eq!(
        fixture
            .catalog
            .defer_library_change(change_id, baseline_lease.lease_generation, 1_230)
            .unwrap(),
        crate::domain::LibraryChangeLeaseUpdateOutcome::Applied
    );
}

fn replaying_inventory(
    run_id: &str,
) -> (InventoryFixture, LibraryChangeId, IncrementalCatalogRoot) {
    let mut fixture = InventoryFixture::new(&["retained.png"]);
    let (change_id, root, volume) = prepare_baseline_closing_wait(&mut fixture, run_id, 1_000);
    fixture
        .catalog
        .capture_persistent_journal_baseline_closing_boundary(
            &PersistentJournalBaselineClosingBoundary {
                change_id,
                volume,
                root_file_reference: JournalFileReference::V3([7; 16]),
                journal_id: JournalIdentifier::new(9).unwrap(),
                closing_next_usn: JournalUsn::new(20).unwrap(),
                protocol_version: 5,
                captured_unix_ms: 1_200,
            },
        )
        .expect("begin nonempty closing replay");
    (fixture, change_id, root)
}

fn admit(fixture: &mut InventoryFixture, now: i64) -> Result<Option<LibraryChangeId>, ScanError> {
    fixture.catalog.persist_persistent_journal_root_failure(
        &PersistentJournalRootFailure {
            root_id: fixture.root_id.clone(),
            root_generation: LibraryRootGeneration::initial(),
            kind: PersistentJournalRootFailureKind::AutomaticMetadataFallback(
                LibraryRecoveryAuthorityReason::BrokerAfterCurrentFailure,
            ),
            failure: PersistentJournalFailure {
                code: "persistent_journal_read_stalled".to_owned(),
                message: "Journal replay failed three times at its retained cursor".to_owned(),
            },
            opening_boundary: None,
        },
        now,
        queue_policy(),
    )
}

fn lease(fixture: &mut InventoryFixture, now: i64) -> LeasedLibraryChange {
    fixture
        .catalog
        .lease_authoritative_library_change(
            &fixture.root_id,
            LibraryRootGeneration::initial(),
            now,
            queue_policy(),
        )
        .unwrap()
        .expect("baseline lease")
}

fn connection(fixture: &InventoryFixture) -> rusqlite::Connection {
    rusqlite::Connection::open(fixture._storage.path().join("catalog.sqlite3")).unwrap()
}

fn control_state(
    fixture: &InventoryFixture,
    change_id: LibraryChangeId,
) -> (String, String, i64, Option<i64>) {
    connection(fixture)
        .query_row(
            "SELECT origin, status, lease_generation, lease_expires_unix_ms
         FROM library_change_queue WHERE id = ?1",
            [i64::try_from(change_id.value()).unwrap()],
            |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?, row.get(3)?)),
        )
        .unwrap()
}

fn load_checkpoint(fixture: &InventoryFixture) -> crate::domain::PersistentJournalCheckpoint {
    fixture
        .catalog
        .load_persistent_journal_checkpoint(&fixture.root_id, LibraryRootGeneration::initial())
        .unwrap()
        .expect("retained checkpoint")
}
