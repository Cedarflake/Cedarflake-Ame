use std::sync::atomic::AtomicUsize;

use crate::domain::{
    FileIdentityEvidence, IncrementalCatalogRoot, JournalFileReference, JournalIdentifier,
    JournalUsn, LibraryChangeQueuePolicy, LibraryRecoveryAuthorityReason,
    MetadataInventoryRunRequest, MetadataInventoryScope, PersistentJournalBaseline,
    PersistentJournalBaselineStartRequest, PersistentJournalCapability,
    PersistentJournalCapabilityState, PersistentJournalContinuityState,
    PersistentJournalVolumeIdentity, ScanRequest,
};
use crate::ports::{CatalogRepository, IncrementalCatalogRepository, PersistentJournalRepository};

use super::*;

struct RetainedSourceDropProbe(Arc<AtomicUsize>);

impl Drop for RetainedSourceDropProbe {
    fn drop(&mut self) {
        self.0.fetch_add(1, Ordering::AcqRel);
    }
}

impl crate::ports::MetadataInventorySource for RetainedSourceDropProbe {
    fn next_page(
        &mut self,
        _max_entries: u32,
        _cancelled: &AtomicBool,
    ) -> Result<crate::domain::MetadataInventoryPage, ScanError> {
        panic!("source pruning must not enumerate retained media")
    }
}

#[test]
fn metadata_inventory_source_pruning_releases_retired_baseline_and_rejects_active_damage() {
    let directory = tempfile::tempdir().unwrap();
    let catalog_path = directory.path().join("catalog.sqlite3");
    let mut catalog = SqliteCatalog::open(catalog_path.clone()).unwrap();
    let (root, baseline) = seed_baseline(&mut catalog, directory.path());
    let drops = Arc::new(AtomicUsize::new(0));
    let mut production = new_production_synchronization_with_connection(
        crate::ports::erase_library_change_source_factory(HealthyFactory),
        test_live_only_connection(),
    );
    production.recovery_sources.publish(
        baseline.change_id,
        Some(RetainedMetadataInventorySource::for_test(
            &baseline.run_id,
            Box::new(RetainedSourceDropProbe(Arc::clone(&drops))),
        )),
    );
    production.recovery_sources.prune(&catalog).unwrap();
    assert_eq!(production.recovery_sources.retained_for_test().len(), 1);
    let connection = rusqlite::Connection::open(&catalog_path).unwrap();
    connection.execute_batch(
        "CREATE TEMP TABLE saved_baseline AS SELECT * FROM library_persistent_journal_baselines;
         DELETE FROM library_persistent_journal_baselines;",
    ).unwrap();
    let error = production.recovery_sources.prune(&catalog).unwrap_err();
    assert_eq!(error.code, "metadata_inventory_recovery_authority_invalid");
    assert_eq!(production.recovery_sources.retained_for_test().len(), 1);
    assert_eq!(drops.load(Ordering::Acquire), 0);
    connection
        .execute_batch(
            "INSERT INTO library_persistent_journal_baselines SELECT * FROM saved_baseline;",
        )
        .unwrap();
    drop(connection);

    let destination = directory.path().join("relocated");
    std::fs::create_dir(&destination).unwrap();
    let request = ScanRequest {
        scan_id: "retire-retained-baseline".to_owned(),
        root_path: destination.to_string_lossy().into_owned(),
        max_items: None,
        max_entries: None,
        preview_edge: 128,
    };
    catalog
        .begin_relocated_scan(
            &request,
            &root,
            &request.root_path,
            &FileIdentityEvidence {
                scheme: "windows-file-id-128-v1".to_owned(),
                value: "0000000000000001:00000000000000000000000000000002".to_owned(),
            },
        )
        .unwrap();
    drop(catalog);
    let mut catalog = SqliteCatalog::open(catalog_path).unwrap();
    let retired = catalog
        .load_metadata_inventory_recovery_authority(baseline.change_id)
        .unwrap()
        .unwrap();
    assert_eq!(retired.run_id, baseline.run_id);
    assert!(retired.retired_unix_ms.is_some());
    assert!(retired.opening_boundary.is_none());
    assert_eq!(
        catalog
            .authorize_metadata_inventory_recovery(&retired)
            .unwrap_err()
            .code,
        "metadata_inventory_recovery_authority_invalid"
    );
    production.recovery_sources.prune(&catalog).unwrap();
    assert!(production.recovery_sources.retained_for_test().is_empty());
    assert_eq!(drops.load(Ordering::Acquire), 1);
    production.recovery_sources.prune(&catalog).unwrap();
    assert_eq!(drops.load(Ordering::Acquire), 1);
}

fn seed_baseline(
    catalog: &mut SqliteCatalog,
    directory: &std::path::Path,
) -> (IncrementalCatalogRoot, PersistentJournalBaseline) {
    let original = directory.join("original");
    std::fs::create_dir(&original).unwrap();
    let request = ScanRequest {
        scan_id: "retained-baseline-initial".to_owned(),
        root_path: original.to_string_lossy().into_owned(),
        max_items: None,
        max_entries: None,
        preview_edge: 128,
    };
    catalog
        .begin_scan(&request, "retained-root", &request.root_path)
        .unwrap();
    catalog
        .prove_live_only_first_import_handoff_for_test(&request.scan_id)
        .unwrap();
    catalog
        .publish_scan(&request.scan_id, "retained-root", 0, 0)
        .unwrap();
    let root = catalog
        .load_incremental_catalog_root("retained-root")
        .unwrap()
        .unwrap();
    catalog
        .save_persistent_journal_capability(&PersistentJournalCapability {
            root_id: root.root_id.clone(),
            root_generation: root.root_generation,
            protocol_version: crate::journal_broker::PROTOCOL_VERSION,
            contract_version: crate::domain::PERSISTENT_JOURNAL_CONTRACT_VERSION,
            state: PersistentJournalCapabilityState::Supported,
            continuity: PersistentJournalContinuityState::BaselineRequired,
            failure: None,
            updated_unix_ms: 1_000,
        })
        .unwrap();
    let baseline = catalog
        .begin_persistent_journal_baseline(
            &PersistentJournalBaselineStartRequest {
                run_id: "retained-baseline-inventory".to_owned(),
                root_id: root.root_id.clone(),
                root_generation: root.root_generation,
                authority_reason: LibraryRecoveryAuthorityReason::ExistingRootBaseline,
                volume: PersistentJournalVolumeIdentity {
                    volume_guid: "fixture-volume".to_owned(),
                    volume_serial: 1,
                },
                root_file_reference: JournalFileReference::V3([1; 16]),
                journal_id: JournalIdentifier::new(44).unwrap(),
                opening_next_usn: JournalUsn::new(20).unwrap(),
                protocol_version: crate::journal_broker::PROTOCOL_VERSION,
                contract_version: crate::domain::PERSISTENT_JOURNAL_CONTRACT_VERSION,
                authorized_unix_ms: 1_000,
            },
            LibraryChangeQueuePolicy::default(),
        )
        .unwrap();
    catalog
        .begin_metadata_inventory(&MetadataInventoryRunRequest {
            run_id: baseline.run_id.clone(),
            root_id: root.root_id.clone(),
            root_generation: root.root_generation,
            epoch: 1,
            scope: MetadataInventoryScope::Root,
            started_unix_ms: 1_000,
        })
        .unwrap();
    (root, baseline)
}
