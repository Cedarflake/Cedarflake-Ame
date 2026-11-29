use crate::domain::{
    JournalFileReference, JournalIdentifier, JournalUsn, LibraryChangeQueuePolicy,
    LibraryRecoveryAuthorityReason, MetadataInventoryEntry, MetadataInventoryEntryKind,
    MetadataInventoryFrontierEntry, MetadataInventoryPage, MetadataInventoryPlaceholderState,
    MetadataInventoryRunRequest, MetadataInventoryScope, PersistentJournalBaselineStartRequest,
    PersistentJournalCapability, PersistentJournalCapabilityState,
    PersistentJournalContinuityState, PersistentJournalVolumeIdentity,
};
use crate::ports::{MetadataInventoryRepository, PersistentJournalRepository};

use super::*;

mod checkpoint;
mod legacy;

#[test]
fn repeated_relocation_retires_active_baselines_and_reopens_the_published_catalog() {
    let mut fixture = Fixture::new();
    let original = fixture.snapshot();
    for (scan_id, run_id) in [
        ("first-relocation", "first-baseline"),
        ("second-relocation", "second-baseline"),
    ] {
        let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
        let baseline = begin_inventory(&mut catalog, &fixture.root, run_id);
        drop(catalog);
        drop(SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap());
        fs::rename(&fixture.original, &fixture.replacement).unwrap();
        fixture.relocate(scan_id, |_| true).unwrap();

        let catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
        assert!(
            catalog
                .load_metadata_inventory_run(run_id)
                .unwrap()
                .is_none()
        );
        assert_retired_authority_history(&fixture, &baseline);
        assert!(
            !catalog
                .load_persistent_journal_baselines()
                .unwrap()
                .iter()
                .any(|value| value.root_id == fixture.root.root_id
                    && value.root_generation == fixture.root.root_generation)
        );
        let current = fixture.current_root();
        assert_eq!(
            current.root_generation.value(),
            fixture.root.root_generation.value() + 1
        );
        assert_eq!(current.active_scan_id.as_deref(), Some(scan_id));
        let published = fixture.snapshot();
        assert_eq!(published.roots.len(), 1);
        assert_eq!(published.assets[0].asset_id, original.assets[0].asset_id);
        assert_eq!(
            published.assets[0].location_id,
            original.assets[0].location_id
        );
        assert_eq!(
            fs::read(&published.assets[0].absolute_path).unwrap(),
            fs::read(fixture.replacement.join("historical.png")).unwrap()
        );
        fixture.root = current;
        std::mem::swap(&mut fixture.original, &mut fixture.replacement);
    }
}

#[test]
fn failed_relocation_rolls_back_inventory_and_baseline_retirement() {
    let fixture = Fixture::new();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let baseline = begin_inventory(&mut catalog, &fixture.root, "rollback-baseline");
    let inventory = catalog
        .load_metadata_inventory_run(&baseline.run_id)
        .unwrap();
    drop(catalog);
    fs::rename(&fixture.original, &fixture.replacement).unwrap();
    let discovery = FileDiscovery::new(&fixture.replacement.to_string_lossy()).unwrap();
    let path = discovery
        .canonical_root()
        .unwrap()
        .to_string_lossy()
        .into_owned();
    let identity = discovery
        .metadata_inventory_root_identity()
        .unwrap()
        .unwrap();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    assert_eq!(
        catalog
            .begin_relocated_scan(
                &request("initial", &fixture.replacement),
                &fixture.root,
                &path,
                &identity
            )
            .unwrap_err()
            .code,
        "catalog_scan_already_exists"
    );
    drop(catalog);
    let catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    assert_eq!(
        catalog
            .load_metadata_inventory_run(&baseline.run_id)
            .unwrap(),
        inventory
    );
    assert_eq!(
        catalog.load_persistent_journal_baselines().unwrap(),
        vec![baseline.clone()]
    );
    assert!(
        catalog
            .load_metadata_inventory_recovery_authority(baseline.change_id)
            .unwrap()
            .unwrap()
            .retired_unix_ms
            .is_none()
    );
    assert_eq!(fixture.current_root(), fixture.root);
}

#[test]
fn same_path_reassociation_retires_the_replaced_identity_baseline() {
    let mut fixture = Fixture::new();
    let mut catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    let baseline = begin_inventory(&mut catalog, &fixture.root, "same-path-baseline");
    drop(catalog);
    fs::rename(&fixture.original, &fixture.replacement).unwrap();
    fs::create_dir(&fixture.original).unwrap();
    fs::copy(
        fixture.replacement.join("historical.png"),
        fixture.original.join("historical.png"),
    )
    .unwrap();
    std::mem::swap(&mut fixture.original, &mut fixture.replacement);
    fixture
        .relocate("same-path-reassociation", |_| true)
        .unwrap();
    let catalog = SqliteCatalog::open(fixture.storage.catalog_path.clone()).unwrap();
    assert!(
        catalog
            .load_metadata_inventory_run(&baseline.run_id)
            .unwrap()
            .is_none()
    );
    assert!(
        catalog
            .load_persistent_journal_baselines()
            .unwrap()
            .is_empty()
    );
    let current = fixture.current_root();
    assert_eq!(current.root_path, fixture.root.root_path);
    assert_eq!(
        current.root_generation.value(),
        fixture.root.root_generation.value() + 1
    );
    assert_ne!(
        current.publication_root_identity,
        fixture.root.publication_root_identity
    );
    assert_eq!(fixture.snapshot().assets.len(), 1);
}

fn assert_retired_authority_history(
    fixture: &Fixture,
    baseline: &crate::domain::PersistentJournalBaseline,
) -> i64 {
    // Read stored history independently of the execution projection so retirement must
    // preserve the original journal/cursor pair and authority fields.
    let connection = rusqlite::Connection::open_with_flags(
        &fixture.storage.catalog_path,
        rusqlite::OpenFlags::SQLITE_OPEN_READ_ONLY,
    )
    .unwrap();
    let (retired, unchanged): (Option<i64>, bool) = connection
        .query_row(
            "SELECT retired_unix_ms,
                    run_id = ?2 AND root_id = ?3 AND root_generation = ?4
                    AND reason = 'existing_root_baseline'
                    AND opening_journal_id = ?5 AND opening_next_usn = ?6
                    AND authorized_unix_ms = ?7
             FROM library_recovery_authorities WHERE change_id = ?1",
            rusqlite::params![
                i64::try_from(baseline.change_id.value()).unwrap(),
                baseline.run_id,
                baseline.root_id,
                i64::try_from(baseline.root_generation.value()).unwrap(),
                baseline.journal_id.to_canonical_text(),
                baseline.opening_next_usn.to_canonical_text(),
                baseline.authorized_unix_ms,
            ],
            |row| Ok((row.get(0)?, row.get(1)?)),
        )
        .unwrap();
    assert!(
        unchanged,
        "retirement must preserve original authority history"
    );
    let retired = retired.expect("retired authority remains recorded");
    assert!(retired >= baseline.authorized_unix_ms);
    retired
}

fn begin_inventory(
    catalog: &mut SqliteCatalog,
    root: &IncrementalCatalogRoot,
    run_id: &str,
) -> crate::domain::PersistentJournalBaseline {
    let now = i64::try_from(
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_millis(),
    )
    .unwrap();
    catalog
        .save_persistent_journal_capability(&PersistentJournalCapability {
            root_id: root.root_id.clone(),
            root_generation: root.root_generation,
            protocol_version: 5,
            contract_version: 1,
            state: PersistentJournalCapabilityState::Supported,
            continuity: PersistentJournalContinuityState::BaselineRequired,
            failure: None,
            updated_unix_ms: now,
        })
        .unwrap();
    let identity = root.publication_root_identity.as_ref().unwrap();
    let baseline = catalog
        .begin_persistent_journal_baseline(
            &PersistentJournalBaselineStartRequest {
                run_id: run_id.to_owned(),
                root_id: root.root_id.clone(),
                root_generation: root.root_generation,
                authority_reason: LibraryRecoveryAuthorityReason::ExistingRootBaseline,
                volume: PersistentJournalVolumeIdentity {
                    volume_guid: "fixture-volume".to_owned(),
                    volume_serial: u64::from_str_radix(&identity.value[..16], 16).unwrap(),
                },
                root_file_reference: JournalFileReference::V3(
                    u128::from_str_radix(&identity.value[17..], 16)
                        .unwrap()
                        .to_le_bytes(),
                ),
                journal_id: JournalIdentifier::new(44).unwrap(),
                opening_next_usn: JournalUsn::new(20).unwrap(),
                protocol_version: 5,
                contract_version: 1,
                authorized_unix_ms: now,
            },
            LibraryChangeQueuePolicy::default(),
        )
        .unwrap();
    catalog
        .begin_metadata_inventory(&MetadataInventoryRunRequest {
            run_id: run_id.to_owned(),
            root_id: root.root_id.clone(),
            root_generation: root.root_generation,
            epoch: 1,
            scope: MetadataInventoryScope::Root,
            started_unix_ms: now,
        })
        .unwrap();
    catalog
        .stage_metadata_inventory_page(
            run_id,
            &MetadataInventoryPage {
                page_index: 1,
                entries: vec![MetadataInventoryEntry {
                    relative_path: "historical.png".to_owned(),
                    kind: MetadataInventoryEntryKind::File,
                    file_size: Some(
                        fs::metadata(Path::new(&root.root_path).join("historical.png"))
                            .unwrap()
                            .len(),
                    ),
                    modified_unix_ms: now,
                    file_identity: None,
                    source_revision: None,
                    placeholder_state: MetadataInventoryPlaceholderState::Available,
                    is_reparse_point: false,
                }],
                cursor: Some("historical.png".to_owned()),
                is_complete: true,
                frontier: vec![MetadataInventoryFrontierEntry::completed(
                    "",
                    Some(identity.clone()),
                )],
            },
            now,
        )
        .unwrap();
    baseline
}
