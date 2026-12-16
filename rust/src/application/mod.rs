#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod analysis_settings;
pub(crate) mod application_data;
pub(crate) mod application_updates;
mod authoritative_library_changes;
mod background_analysis;
mod catalog_reclamation;
mod catalog_session;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod classification_acceleration;
#[cfg(any(all(windows, feature = "classification-worker"), test))]
pub(crate) mod classification_analysis;
#[cfg(any(all(windows, feature = "classification-worker"), test))]
pub(crate) mod classification_candidate;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod classification_configuration;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod classification_desktop;
pub(crate) mod classification_discovery;
pub(crate) mod classification_dispatch;
pub(crate) mod classification_features;
pub(crate) mod classification_matching;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod classification_model_installation;
pub(crate) mod classification_residency;
pub(crate) mod classification_retry;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod classification_runtime;
pub(crate) mod classification_screening;
pub(crate) mod classification_selection;
pub(crate) mod classification_verification;
mod directory_synchronization;
pub(crate) mod exact_duplicate_review;
pub(crate) mod exact_duplicates;
pub(crate) mod file_operations;
pub(crate) mod gallery_duplicates;
mod image_feature_reuse;
mod incremental_library_changes;
#[cfg(windows)]
pub(crate) mod indexed_startup;
mod library_change_observer;
mod library_change_queue;
/// flutter_rust_bridge:ignore
mod library_synchronization;
mod load_catalog;
mod metadata_inventory;
pub(crate) mod organization;
pub(crate) mod organization_archive;
pub(crate) mod organization_batch;
pub(crate) mod organization_cleanup;
pub(crate) mod organization_conflicts;
pub(crate) mod organization_review;
mod persistent_journal_continuity;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod photo_index;
mod preview;
mod preview_cleanup;
mod preview_health;
#[cfg(test)]
mod preview_performance_acceptance;
mod preview_reclamation;
mod preview_recovery;
pub(crate) mod rule_album;
mod scan_library;
#[cfg(all(windows, feature = "classification-worker"))]
mod semantic_image;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod semantic_requests;
mod semantic_retrieval;
pub(crate) mod sidebar_order;
pub(crate) mod similar_images;
mod storage;
pub(crate) mod viewer_source;

#[cfg(test)]
pub(crate) use authoritative_library_changes::process_ready_authoritative_library_change_cancellable;
pub(crate) use authoritative_library_changes::{
    AuthoritativeLibraryChangeReport, AuthoritativeRecoveryPolicy, defer_authoritative_change,
    process_leased_authoritative_library_change_cancellable, retry_authoritative_change,
};
#[cfg(not(test))]
pub(crate) use catalog_reclamation::schedule_catalog_reclamation_recovery;
pub use catalog_reclamation::{
    cancel_catalog_reclamation, load_catalog_reclamation, start_catalog_reclamation,
};
pub(crate) use catalog_reclamation::{
    catalog_reclamation_snapshot, preempt_catalog_reclamation, schedule_catalog_reclamation,
};
pub use directory_synchronization::{plan_library_changes, reconcile_path_evidence};
pub use incremental_library_changes::process_ready_library_changes;
pub(crate) use incremental_library_changes::process_ready_library_changes_in_lane;
pub(crate) use incremental_library_changes::process_ready_library_changes_in_lane_cancellable;
pub(crate) use incremental_library_changes::process_ready_metadata_inventory_recovery_candidates_cancellable;
pub(crate) use incremental_library_changes::process_ready_unowned_recovery_paths_cancellable;
pub use library_change_queue::enqueue_library_change_plan;
pub(crate) use load_catalog::load_gallery_group_members;
pub use load_catalog::{
    load_catalog, load_catalog_around_asset, load_catalog_around_location,
    load_catalog_asset_by_id, load_catalog_at_time, load_catalog_query_snapshot,
    load_catalog_time_snapshot, load_gallery_layout_manifest_chunk, load_gallery_timeline,
    load_library_folders, unregister_library_root,
};
pub(crate) use metadata_inventory::{
    MetadataInventoryProgressPhase, MetadataInventoryRecoveryExecution,
    MetadataInventoryRecoveryPage, MetadataInventoryRecoveryReport, MetadataInventoryWorkerControl,
    RetainedMetadataInventorySource, leased_change_requires_metadata_inventory,
    process_leased_metadata_inventory_change_with_retained_source,
};
pub(crate) use persistent_journal_continuity::{
    JournalCaptureWindowReport, catch_up_persistent_journal_window,
};
pub use preview::materialize_preview;
pub(crate) use preview_cleanup::{acquire_preview_generation, acquire_preview_reclamation};
pub use preview_cleanup::{cancel_preview_cleanup, clear_previews, clear_retired_previews};
pub use preview_recovery::{
    PreviewRecoveryPhase, PreviewRecoverySnapshot, preview_recovery_snapshot,
};
#[cfg(test)]
pub(crate) use scan_library::run_scan_with_storage;
pub use scan_library::{
    cancel_retained_scan, cancel_scan, load_paused_scan, load_recoverable_scan, pause_scan,
    relocate_root_and_scan, resume_scan, run_scan, suspend_scan,
};
pub(crate) use storage::{StoragePaths, storage_paths};
pub use storage::{load_storage_status, update_storage_settings};
pub(crate) use viewer_source::acquire_viewer_source;
pub use viewer_source::{ViewerSourceLease, ViewerSourceRequest};

pub(crate) fn reserve_production_library_synchronization_start_ticket()
-> Result<u64, crate::domain::ScanError> {
    library_synchronization::reserve_production_library_synchronization_start_ticket()
}

pub(crate) fn reserve_production_library_synchronization_stop_fence()
-> Result<u64, crate::domain::ScanError> {
    library_synchronization::reserve_production_library_synchronization_stop_fence()
}

pub(crate) fn start_production_library_synchronization(
    owner_ticket: u64,
) -> Result<crate::domain::LibrarySynchronizationSnapshot, crate::domain::ScanError> {
    library_synchronization::start_production_library_synchronization(owner_ticket)
}

pub(crate) fn poll_production_library_synchronization(
    owner_ticket: u64,
) -> Result<crate::domain::LibrarySynchronizationSnapshot, crate::domain::ScanError> {
    library_synchronization::poll_production_library_synchronization(owner_ticket)
}

pub(crate) fn stop_production_library_synchronization(
    cancellation_fence: u64,
) -> Result<(), crate::domain::ScanError> {
    library_synchronization::stop_production_library_synchronization(cancellation_fence)
}

#[cfg(test)]
pub(crate) static PREVIEW_LIFECYCLE_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

pub(crate) const INVALIDATED_MEDIA_METADATA_ENGINE_ID: &str = "ame-invalidated-media-metadata";
pub(crate) const INVALIDATED_MEDIA_METADATA_ENGINE_VERSION: &str = "0";

pub(crate) fn media_metadata_is_invalidated(location: &crate::domain::AssetLocationView) -> bool {
    location.metadata_engine_id == INVALIDATED_MEDIA_METADATA_ENGINE_ID
        && location.metadata_engine_version == INVALIDATED_MEDIA_METADATA_ENGINE_VERSION
}
pub(crate) mod analysis_scheduling;
