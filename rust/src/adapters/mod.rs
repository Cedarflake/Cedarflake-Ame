#[cfg(windows)]
mod analysis_source;
pub(crate) mod application_data;
mod catalog_capacity;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) mod photo_analysis;
pub(crate) use catalog_capacity::LocalCatalogCapacity;
mod classification_feature_cache;
mod semantic_feature_store;
pub(crate) use semantic_feature_store::SqliteSemanticFeatureStore;
#[cfg(all(windows, any(feature = "classification-worker", test)))]
pub(crate) mod classification_image_input;
#[cfg(any(all(windows, feature = "classification-worker"), test))]
mod classification_installation;
#[cfg(feature = "classification-worker")]
pub(crate) mod classification_runtime;
mod classification_vocabulary;
mod durable_local_metadata_inventory;
mod exact_content_reader;
mod exif_metadata;
mod image_orientation;
#[cfg(windows)]
mod journal_boundary;
#[cfg(windows)]
mod journal_runtime;
#[cfg(all(windows, test))]
pub(crate) use journal_runtime::journal_runtime_factory_for_test;
#[cfg(windows)]
pub(crate) use journal_runtime::{NativeJournalConnection, production_journal_runtime_factory};
mod jpeg_preview;
#[cfg(windows)]
pub(crate) use journal_boundary::resume_boundary_source;
#[cfg(all(windows, test))]
pub(crate) use journal_boundary::session_boundary_source;
mod local_files;
pub(crate) use local_files::LocalPublicationNamespaces;
mod local_source_state;
#[cfg(windows)]
mod windows_file_operations;
pub(crate) use local_source_state::LocalSourceState;
#[cfg(windows)]
pub use windows_file_operations::WindowsFileOperations;
#[cfg(test)]
mod local_metadata_inventory;
mod media_inspector;
#[cfg(any(windows, test))]
mod metadata_copy;
mod persistent_journal;
#[cfg(test)]
pub(crate) use persistent_journal::{
    PersistentJournalBrokerRoot, SessionBackedPersistentJournalVolumeReader,
};
#[cfg(windows)]
pub(crate) mod windows_search_index;
pub(crate) use exact_content_reader::GuardedExactContentReader;
mod preview_cache;
mod preview_cache_storage;
pub(crate) use preview_cache_storage::LocalPreviewCacheStorage;
mod similar_image_reader;
mod sqlite_catalog;
pub(crate) use similar_image_reader::GuardedSimilarImageReader;
pub(crate) use sqlite_catalog::SqliteFileOperationSelection;
pub(crate) mod storage_files;
mod storage_settings;
#[cfg(windows)]
mod windows_identity_journal;
#[cfg(windows)]
pub(crate) use windows_identity_journal::production_factory as production_identity_journal_factory;
#[cfg(windows)]
mod windows_library_change_source;

pub use classification_feature_cache::SqliteClassificationFeatureCache;
#[cfg(all(windows, feature = "classification-worker"))]
pub(crate) use classification_installation::ClassificationInstallationStore;
pub use classification_vocabulary::{
    CuratedClassificationVocabulary, LocalClassificationVocabulary,
};
pub(crate) use durable_local_metadata_inventory::DurableLocalMetadataInventory;
#[cfg(all(windows, test))]
pub(crate) use local_files::force_publication_namespace_guard_failure_for_test;
#[cfg(windows)]
pub(crate) use local_files::locate_library_root;
#[cfg(test)]
pub(crate) use local_files::open_preview_source;
#[cfg(windows)]
pub(crate) use local_files::open_viewer_source_guard;
#[cfg(test)]
pub(crate) use local_files::read_catalog_identity;
pub use local_files::{FileDiscovery, inspect_root_availability, revalidate_file_state};
pub(crate) use local_files::{
    LocalPreviewSources, PreviewCacheNamespace, PreviewPublicationGuard,
    PublicationGuardedFileDiscovery, revalidate_open_preview_source,
};
#[cfg(test)]
pub(crate) use local_files::{
    canonical_source_root_path, configured_root_open_count, file_identity_evidence,
    gate_source_enumeration, reset_configured_root_open_instrumentation,
    reset_root_availability_metadata_probe_instrumentation,
    reset_source_content_open_instrumentation, reset_source_enumeration_instrumentation,
    root_availability_metadata_probe_count, source_content_open_count,
    source_directory_open_count as source_spool_open_count, source_entry_read_count,
    source_peak_staged_window,
};
#[cfg(test)]
pub(crate) use local_metadata_inventory::{
    LocalMetadataInventory, reset_source_root_entry_enumeration_count, source_directory_open_count,
    source_root_entry_enumeration_count,
};
pub(crate) use media_inspector::LocalMediaInspector;
pub use preview_cache::LocalPreviewStore;
pub(crate) use preview_cache::open_preview_cache_operation_namespace;
#[cfg(test)]
pub(crate) use preview_cache::{
    PREVIEW_ALGORITHM_ID, PREVIEW_ALGORITHM_VERSION, PREVIEW_CACHE_VERSION,
    PREVIEW_ORIENTATION_CONTRACT, current_preview_artifact_key, fail_next_atomic_replace_for_test,
    is_current_preview_artifact, prepare_preview_root, prepare_preview_root_with_namespace_probe,
    replace_file_atomically_for_test, seed_legacy_jpeg_preview,
};
pub(crate) use sqlite_catalog::MetadataInventorySpoolExecution;
pub use sqlite_catalog::{SqliteCatalog, SqliteFileOperationJournal};
pub(crate) use sqlite_catalog::{
    SqliteCatalogReadExecutor, SqliteCatalogSession, SqliteCatalogSpaceMaintenance,
    SqliteOrganizationBatch,
};
#[cfg(test)]
pub(crate) use sqlite_catalog::{
    WatcherRecoveryObservation, full_schema_validation_count, reset_full_schema_validation_count,
    set_before_catalog_delta_commit_hook, set_before_metadata_inventory_spool_commit_hook,
    set_before_scan_projection_replacement_hook,
};
pub use storage_settings::SqliteStorageSettings;
#[cfg(all(windows, test))]
pub(crate) use windows_library_change_source::{
    native_need_rescan_batch_for_test, observer_root_handle_open_count,
    reset_observer_root_handle_open_count,
};
pub(crate) fn production_library_change_source_factory() -> crate::ports::LibraryChangeSourceStarter
{
    std::sync::Arc::new(|request| {
        #[cfg(windows)]
        {
            windows_library_change_source::start_windows_library_change_source(request)
                .map(|source| Box::new(source) as crate::ports::BoxedLibraryChangeSource)
        }
        #[cfg(not(windows))]
        {
            let _ = request;
            Err(crate::domain::LibraryChangeSourceError::new(
                "library_change_source_unsupported",
                "Continuous library synchronization is currently supported only on Windows",
            ))
        }
    })
}
#[cfg(windows)]
pub(crate) mod analysis_capacity;
#[cfg(windows)]
pub(crate) mod application_updates;
#[cfg(windows)]
pub(crate) mod windows_package_identity;
