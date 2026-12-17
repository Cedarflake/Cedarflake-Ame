use std::fmt::{Display, Formatter};

pub mod storage_versions;

pub(crate) mod analysis_capacity;
pub mod application_update;
pub mod classification;
pub mod classification_acceleration;
pub mod classification_catalog;
pub mod classification_configuration;
pub mod classification_review;
pub mod classification_selection;
pub mod exact_duplicate_review;
pub(crate) mod exact_duplicates;
pub mod file_operation_exports;
pub mod file_operation_journal;
pub mod file_operation_publication;
pub mod file_operation_selection;
pub mod file_operation_task;
pub mod file_operations;
pub(crate) mod file_template;
pub mod image_features;
mod path_display;
pub(crate) mod semantic_discovery;
pub mod semantic_results;
pub(crate) use path_display::user_visible_path;
pub mod media_metadata;
pub use media_metadata::CameraMetadata;
pub mod analysis_settings;
pub mod organization;
pub mod organization_archive;
pub mod organization_batch;
pub mod organization_cleanup;
pub mod organization_conflicts;
pub mod organization_queue;
pub mod organization_review;
pub mod photo_index;
pub mod photo_people;
pub mod photo_place;
pub mod photo_quality;
pub mod rule_album;
pub mod sidebar_order;
pub(crate) mod similar_images;
pub use exact_duplicates::{
    DuplicateLocationAvailability, ExactAnalysisPhase, ExactAnalysisProgress, ExactDuplicateGroup,
    ExactDuplicateGroupCursor, ExactDuplicateGroupPage, ExactDuplicateLocation,
    ExactDuplicateLocationPage, GalleryDuplicateAnnotation, GalleryDuplicatePage,
};

mod journal_scope_recovery;
pub use journal_scope_recovery::JournalScopeRecoveryOutcome;

pub mod gallery_groups;
pub mod gallery_metadata_filter;
pub mod gallery_query_snapshot;
pub mod gallery_scroll_section;
pub use gallery_query_snapshot::{GalleryQueryAnchor, GalleryQuerySnapshot};
pub mod gallery_time_snapshot;
pub use gallery_time_snapshot::{GalleryTimeIntent, GalleryTimeSnapshot};

mod library_catalog_delta;
pub(crate) mod library_change;
mod library_change_catch_up;
pub(crate) mod library_change_queue;
mod library_metadata_inventory;
mod media_admission_recheck;
pub use media_admission_recheck::MediaAdmissionRecheck;
pub(crate) mod library_synchronization;
pub(crate) mod persistent_journal;
mod scan_publication;
mod scan_resume_coverage;
mod source_discovery;
mod stable_identity;
pub(crate) use stable_identity::stable_id;

pub(crate) use scan_publication::{
    RetainedScanIssue, ScanPublicationReceipt, StagedValidationOutcome,
};
pub(crate) use scan_resume_coverage::ScanResumeCoverage;
pub use source_discovery::{FileVisit, FileVisitOutcome};

pub use library_catalog_delta::{
    CatalogDeltaBatch, CatalogDeltaMutation, CatalogDeltaPublication,
    CatalogDeltaPublicationStatus, IncrementalCatalogRoot, IncrementalLibraryChangeReport,
    LibraryChangeCompletion, RetainedPreviewExpectation, TerminalMediaEvidence,
    TerminalMediaEvidenceUpdate,
};
pub use library_change::{
    CatalogFreshnessCause, CatalogFreshnessState, DerivedEvidenceDisposition,
    IncrementalReconciliationDecision, IncrementalReconciliationOutcome, LibraryChangeIntent,
    LibraryChangeIntentKind, LibraryChangeLane, LibraryChangeObservation,
    LibraryChangeObservationKind, LibraryChangeObserverPoll, LibraryChangeOrigin,
    LibraryChangePlanningContext, LibraryChangePlanningError, LibraryChangePlanningIssue,
    LibraryChangePlanningLimits, LibraryChangePlanningResult, LibraryChangeRestartPolicy,
    LibraryChangeScope, LibraryChangeSourceBatch, LibraryChangeSourceError,
    LibraryChangeSourceHealth, LibraryChangeSourceStopReport, LibraryRootGeneration,
    ReconciliationFileEvidence, ReconciliationObservedState,
};
pub use library_change_catch_up::LibraryChangeCatchUpEvidence;
#[cfg(test)]
pub use library_change_catch_up::{LibraryChangeCatchUpCheckpoint, LibraryChangeCatchUpQueueBatch};
pub use library_change_queue::{
    DurableLibraryChange, LeasedLibraryChange, LibraryChangeCapacityDeferral,
    LibraryChangeEnqueueReport, LibraryChangeFailure, LibraryChangeId, LibraryChangeLeaseIdentity,
    LibraryChangeLeaseUpdateOutcome, LibraryChangeQueueHealth, LibraryChangeQueueMetrics,
    LibraryChangeQueuePolicy, LibraryChangeQueueStatus,
};
pub use library_metadata_inventory::{
    LibraryRecoveryAuthority, LibraryRecoveryAuthorityReason, LibraryRecoveryOpeningBoundary,
    MetadataInventoryCleanupReport, MetadataInventoryComparisonStatus,
    MetadataInventoryComparisonUpdate, MetadataInventoryEntry, MetadataInventoryEntryKind,
    MetadataInventoryFrontierEntry, MetadataInventoryFrontierState, MetadataInventoryPage,
    MetadataInventoryPlaceholderState, MetadataInventoryReport, MetadataInventoryRun,
    MetadataInventoryRunRequest, MetadataInventoryRunStatus, MetadataInventoryScope,
    MetadataInventoryStartRequest,
};
pub use library_synchronization::{
    LibraryRootSynchronizationStatus, LibrarySynchronizationPhase, LibrarySynchronizationSnapshot,
};
pub use persistent_journal::{
    JournalFileReference, JournalIdentifier, JournalUsn, PERSISTENT_JOURNAL_CONTRACT_VERSION,
    PersistentJournalBaseline, PersistentJournalBaselineClosingBoundary,
    PersistentJournalBaselinePhase, PersistentJournalBaselineStartRequest,
    PersistentJournalCapability, PersistentJournalCapabilityState, PersistentJournalCheckpoint,
    PersistentJournalContinuityState, PersistentJournalCrossRootLineage,
    PersistentJournalDirectoryChange, PersistentJournalEnrollmentBatch,
    PersistentJournalEnrollmentReport, PersistentJournalFailure, PersistentJournalLineageState,
    PersistentJournalPendingRename, PersistentJournalRangeState, PersistentJournalReadFailure,
    PersistentJournalReadPage, PersistentJournalRootFailure, PersistentJournalRootFailureKind,
    PersistentJournalRootReadOutcome, PersistentJournalSourceRange, PersistentJournalVolumeBatch,
    PersistentJournalVolumeIdentity, PersistentJournalVolumePage, persistent_journal_batch_id,
    persistent_journal_batch_id_from_payload, persistent_journal_batch_payload,
    persistent_journal_batch_payload_contains_lineage,
    persistent_journal_batch_payload_contains_pending_lineage_source,
    persistent_journal_batch_payload_matches_source_range, persistent_journal_pending_rename_id,
};
pub(crate) use persistent_journal::{
    PersistentJournalBatchPayloadChildren, persistent_journal_batch_payload_children,
    persistent_journal_canonical_intent_entry, persistent_journal_canonical_lineage_entry,
    persistent_journal_pending_rename_from_payload_entry,
};

#[derive(Clone, Debug)]
pub struct ScanRequest {
    pub scan_id: String,
    pub root_path: String,
    pub max_items: Option<u32>,
    pub max_entries: Option<u32>,
    pub preview_edge: u32,
}

#[derive(Clone, Debug)]
pub struct RecoverableScan {
    pub scan_id: String,
    pub root_path: String,
    pub display_root_path: String,
    pub max_items: Option<u32>,
    pub max_entries: Option<u32>,
    pub preview_edge: u32,
    pub visited_entries: u64,
    pub accepted_items: u64,
    pub issue_count: u64,
}

#[derive(Clone, Debug, Default)]
pub struct ScanCheckpoint {
    pub last_visited_relative_path: Option<String>,
    pub visited_entries: u64,
    pub accepted_items: u64,
    pub issue_count: u64,
    pub requires_previous_snapshot: bool,
}

#[derive(Clone, Debug)]
pub struct StorageConfiguration {
    pub catalog_path: String,
    pub preview_root: String,
    pub preview_budget_bytes: u64,
}

#[derive(Clone, Debug)]
pub struct StorageStatus {
    pub settings_path: String,
    pub active_catalog_path: String,
    pub active_preview_root: String,
    pub configured_catalog_path: String,
    pub configured_preview_root: String,
    pub configured_catalog_display_path: String,
    pub configured_preview_display_path: String,
    pub preview_budget_bytes: u64,
    pub preview_used_bytes: u64,
    pub catalog_used_bytes: u64,
    pub catalog_live_bytes: u64,
    pub catalog_reclaimable_bytes: u64,
    pub catalog_reclamation: CatalogReclamationSnapshot,
    pub requires_restart: bool,
    pub retired_preview_roots: Vec<RetiredPreviewRootView>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CatalogReclamationPhase {
    Idle,
    Queued,
    Inspecting,
    WaitingForIdle,
    CheckingCapacity,
    Converting,
    Reclaiming,
    Completed,
    Cancelled,
    Failed,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CatalogReclamationSnapshot {
    pub operation_id: Option<String>,
    pub phase: CatalogReclamationPhase,
    pub catalog_file_bytes: u64,
    pub live_bytes: u64,
    pub reclaimable_bytes: u64,
    pub reclaimed_bytes: u64,
    pub required_temporary_bytes: Option<u64>,
    pub available_temporary_bytes: Option<u64>,
    pub error_code: Option<String>,
    pub error_message: Option<String>,
}

impl CatalogReclamationSnapshot {
    pub fn idle() -> Self {
        Self {
            operation_id: None,
            phase: CatalogReclamationPhase::Idle,
            catalog_file_bytes: 0,
            live_bytes: 0,
            reclaimable_bytes: 0,
            reclaimed_bytes: 0,
            required_temporary_bytes: None,
            available_temporary_bytes: None,
            error_code: None,
            error_message: None,
        }
    }

    pub fn is_active(&self) -> bool {
        matches!(
            self.phase,
            CatalogReclamationPhase::Queued
                | CatalogReclamationPhase::Inspecting
                | CatalogReclamationPhase::WaitingForIdle
                | CatalogReclamationPhase::CheckingCapacity
                | CatalogReclamationPhase::Converting
                | CatalogReclamationPhase::Reclaiming
        )
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum CatalogAutoVacuumMode {
    None,
    Full,
    Incremental,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct CatalogSpaceUsage {
    pub page_size: u64,
    pub page_count: u64,
    pub freelist_count: u64,
    pub auto_vacuum: CatalogAutoVacuumMode,
}

impl CatalogSpaceUsage {
    pub fn catalog_file_bytes(self) -> u64 {
        self.page_count.saturating_mul(self.page_size)
    }

    pub fn reclaimable_bytes(self) -> u64 {
        self.freelist_count.saturating_mul(self.page_size)
    }

    pub fn live_bytes(self) -> u64 {
        self.catalog_file_bytes()
            .saturating_sub(self.reclaimable_bytes())
    }
}

#[derive(Clone, Debug)]
pub struct RetiredPreviewRootView {
    pub preview_root: String,
    pub display_path: String,
}

#[derive(Clone, Debug)]
pub struct StorageSettingsUpdate {
    pub catalog_directory: Option<String>,
    pub preview_cache_directory: Option<String>,
    pub preview_budget_bytes: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FileIdentityEvidence {
    pub scheme: String,
    pub value: String,
}

/// Filesystem-owned evidence that the bytes reachable through a file identity may have changed.
/// Windows ChangeTime is cheap change evidence, not a content fingerprint.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SourceRevisionEvidence {
    pub scheme: String,
    pub value: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AssetLocationView {
    pub asset_id: String,
    pub location_id: String,
    pub root_id: String,
    pub scan_id: String,
    pub absolute_path: String,
    pub display_path: String,
    pub relative_path: String,
    pub preview_path: String,
    pub file_size: u64,
    pub created_unix_ms: Option<i64>,
    pub modified_unix_ms: i64,
    pub file_identity: Option<FileIdentityEvidence>,
    pub source_revision: Option<SourceRevisionEvidence>,
    pub source_generation: u64,
    pub width: u32,
    pub height: u32,
    pub preview_status: PreviewStatus,
    pub preview_issue_code: Option<String>,
    pub preview_issue_message: Option<String>,
    pub metadata_engine_id: String,
    pub metadata_engine_version: String,
    pub camera: CameraMetadata,
    pub capture_time: Option<CaptureTimeEvidence>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum PreviewStatus {
    Pending,
    Ready,
    Failed,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CaptureTimeEvidence {
    pub local_time: String,
    pub offset_minutes: Option<i16>,
    pub source: CaptureTimeSource,
    pub raw_value: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum CaptureTimeSource {
    Original,
    Digitized,
    Image,
}

#[derive(Clone, Debug)]
pub struct MetadataInspection {
    pub engine_id: String,
    pub engine_version: String,
    pub camera: CameraMetadata,
    pub capture_time: Option<CaptureTimeEvidence>,
    pub issues: Vec<ScanIssue>,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum ImageOrientation {
    #[default]
    Normal,
    FlipHorizontal,
    Rotate180,
    FlipVertical,
    Rotate90FlipHorizontal,
    Rotate90,
    Rotate270FlipHorizontal,
    Rotate270,
}

impl ImageOrientation {
    pub fn display_dimensions(self, width: u32, height: u32) -> (u32, u32) {
        match self {
            Self::Rotate90
            | Self::Rotate270
            | Self::Rotate90FlipHorizontal
            | Self::Rotate270FlipHorizontal => (height, width),
            Self::Normal | Self::FlipHorizontal | Self::Rotate180 | Self::FlipVertical => {
                (width, height)
            }
        }
    }
}

#[derive(Clone, Debug)]
pub struct MediaInspection {
    pub width: u32,
    pub height: u32,
    pub metadata: MetadataInspection,
}

#[derive(Clone, Debug)]
pub struct PreviewRequest {
    pub location_id: String,
    pub expected_root_id: String,
    pub expected_scan_id: String,
    pub expected_source_revision: Option<SourceRevisionEvidence>,
    pub expected_source_generation: u64,
    pub preview_edge: u32,
    /// An explicit retry is a force-regenerate request, not merely permission to retry a failure.
    pub retry_failed: bool,
    pub protected_location_ids: Vec<String>,
}

#[derive(Clone, Debug)]
pub struct LibraryRootView {
    pub root_id: String,
    pub path: String,
    pub display_path: String,
    pub active_scan_id: Option<String>,
    pub created_unix_ms: i64,
    pub asset_count: u64,
    pub issue_count: u64,
    pub availability: LibraryRootAvailability,
    pub availability_message: Option<String>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LibraryRootAvailability {
    Unknown,
    Available,
    Missing,
    Inaccessible,
    Offline,
}

#[derive(Clone, Debug)]
pub struct RootAvailabilityEvidence {
    pub availability: LibraryRootAvailability,
    pub message: Option<String>,
}

#[derive(Clone, Debug)]
pub struct CatalogSnapshot {
    pub catalog_path: String,
    pub revision: u64,
    pub query_id: String,
    pub roots: Vec<LibraryRootView>,
    pub assets: Vec<gallery_groups::GalleryEntry>,
    pub previous_cursor: Option<CatalogCursor>,
    pub next_cursor: Option<CatalogCursor>,
    pub query_anchor_resolution: Option<GalleryLocationAnchorResolution>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryLocationAnchorResolution {
    pub requested_location_id: String,
    pub location_id: Option<String>,
    pub ordinal: Option<u64>,
    pub window_start_ordinal: u64,
}

#[derive(Clone, Debug)]
pub struct CatalogCursor {
    pub revision: u64,
    pub query_id: String,
    pub primary_missing: bool,
    pub primary_text: String,
    pub primary_number: i64,
    pub root_id: String,
    pub location_id: String,
    pub group_key: Option<gallery_groups::GalleryGroupKey>,
}

#[derive(Clone, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum GallerySortKey {
    CaptureTime,
    CreatedTime,
    ModifiedTime,
    FileName,
    LibraryAdmission,
}

#[derive(Clone, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum GallerySortDirection {
    Ascending,
    Descending,
}

#[derive(Clone, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum GalleryDuplicateMode {
    All,
    Merged,
}

#[derive(Clone, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum GalleryCollection {
    Library,
    Favorites,
    Album {
        album_id: String,
    },
    SmartAlbum {
        category_id: Option<String>,
        review: classification_review::ClassificationReviewFilter,
    },
    Person {
        person_id: u64,
        cursor: u64,
    },
    OnThisDay {
        today: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        year: Option<u16>,
        skip_screenshots: bool,
        excluded_roots: Vec<String>,
        hidden_assets: Vec<String>,
    },
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryQuery {
    pub collection: GalleryCollection,
    pub organization_queue: Option<organization_queue::OrganizationQueue>,
    pub new_since_admission: Option<u64>,
    pub root_id: Option<String>,
    pub folder_relative_path: Option<String>,
    pub include_descendants: bool,
    pub search_text: String,
    pub semantic_results: Option<semantic_results::SemanticResultManifest>,
    pub metadata_filter: gallery_metadata_filter::GalleryMetadataFilter,
    pub sort_key: GallerySortKey,
    pub sort_direction: GallerySortDirection,
    pub duplicate_mode: GalleryDuplicateMode,
    pub group_filter: gallery_groups::GalleryGroupFilter,
}

impl Default for GalleryQuery {
    fn default() -> Self {
        Self {
            collection: GalleryCollection::Library,
            organization_queue: None,
            new_since_admission: None,
            root_id: None,
            folder_relative_path: None,
            include_descendants: true,
            search_text: String::new(),
            semantic_results: None,
            metadata_filter: gallery_metadata_filter::GalleryMetadataFilter::default(),
            sort_key: GallerySortKey::CaptureTime,
            sort_direction: GallerySortDirection::Descending,
            duplicate_mode: GalleryDuplicateMode::All,
            group_filter: gallery_groups::GalleryGroupFilter::Unrestricted,
        }
    }
}

impl GalleryQuery {
    pub fn folds_duplicates(&self) -> bool {
        self.group_filter != gallery_groups::GalleryGroupFilter::Unrestricted
            || self.organization_queue.is_some()
            || matches!(
                self.collection,
                GalleryCollection::Album { .. } | GalleryCollection::SmartAlbum { .. }
            )
            || self.duplicate_mode == GalleryDuplicateMode::Merged
    }

    pub(crate) fn order_direction(&self) -> &GallerySortDirection {
        if self.semantic_results.is_some() {
            &GallerySortDirection::Ascending
        } else if self.sort_key == GallerySortKey::LibraryAdmission {
            &GallerySortDirection::Descending
        } else {
            &self.sort_direction
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryTimeBucket {
    pub month_key: Option<String>,
    pub item_count: u64,
    pub aspect_ratio_milli_sum: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryTimeline {
    pub revision: u64,
    pub query_id: String,
    pub total_items: u64,
    pub total_source_items: u64,
    pub buckets: Vec<GalleryTimeBucket>,
    pub scroll_sections: Vec<gallery_scroll_section::GalleryScrollSection>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryLayoutDateGroup {
    pub date_key: Option<String>,
}

#[derive(Clone, Debug)]
pub struct GalleryLayoutManifestCursor {
    pub revision: u64,
    pub query_id: String,
    pub total_items: u64,
    pub next_ordinal: u64,
    pub after: CatalogCursor,
}

#[derive(Clone, Debug)]
pub struct GalleryLayoutManifestChunk {
    pub revision: u64,
    pub query_id: String,
    pub total_items: u64,
    pub start_ordinal: u64,
    pub location_ids: Vec<String>,
    pub entry_ids: Vec<String>,
    pub aspect_ratio_milli: Vec<u16>,
    pub date_group_indices: Vec<u16>,
    pub date_groups: Vec<GalleryLayoutDateGroup>,
    pub flags: Vec<u8>,
    pub next_cursor: Option<GalleryLayoutManifestCursor>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GalleryTimeAnchor {
    pub revision: u64,
    pub query_id: String,
    pub month_key: Option<String>,
    pub item_offset: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryFolderView {
    pub root_id: String,
    pub relative_path: String,
    pub name: String,
    pub direct_asset_count: u64,
    pub descendant_asset_count: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryFolderCursor {
    pub revision: u64,
    pub root_id: String,
    pub parent_relative_path: String,
    pub relative_path: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryFolderPage {
    pub revision: u64,
    pub root_id: String,
    pub parent_relative_path: String,
    pub folders: Vec<LibraryFolderView>,
    pub next_cursor: Option<LibraryFolderCursor>,
    pub disposition: LibraryFolderPageDisposition,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum LibraryFolderPageDisposition {
    Replace,
    Append,
}

#[derive(Clone, Debug)]
pub struct ScanIssue {
    pub path: Option<String>,
    pub code: String,
    pub message: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ConsolidatedLibraryRoot {
    pub previous_root_id: String,
    pub relative_path: String,
}

#[derive(Clone, Debug)]
pub enum ScanEvent {
    Started {
        scan_id: String,
        root_path: String,
        item_limit: Option<u32>,
        entry_limit: Option<u32>,
    },
    Progress {
        scan_id: String,
        visited_entries: u64,
        accepted_items: u64,
        issue_count: u64,
    },
    Finalizing {
        scan_id: String,
        validated_items: u64,
        total_items: u64,
        visited_entries: u64,
        accepted_items: u64,
        issue_count: u64,
    },
    AssetDiscovered {
        scan_id: String,
        asset: Box<AssetLocationView>,
    },
    Issue {
        scan_id: String,
        issue: ScanIssue,
    },
    Completed {
        scan_id: String,
        root_id: String,
        asset_count: u64,
        issue_count: u64,
        catalog_path: String,
        was_limited: bool,
        consolidated_roots: Vec<ConsolidatedLibraryRoot>,
    },
    Cancelled {
        scan_id: String,
        accepted_items: u64,
        issue_count: u64,
    },
    Paused {
        scan_id: String,
        visited_entries: u64,
        accepted_items: u64,
        issue_count: u64,
    },
    Stale {
        scan_id: String,
        accepted_items: u64,
        issue_count: u64,
    },
    Failed {
        scan_id: String,
        code: String,
        message: String,
    },
    AlreadyCovered {
        scan_id: String,
        root_id: String,
        relative_path: String,
    },
}

#[derive(Clone, Debug)]
pub enum PreviewCleanupEvent {
    Started {
        operation_id: String,
        total_files: u64,
        total_bytes: u64,
    },
    Progress {
        operation_id: String,
        processed_files: u64,
        removed_files: u64,
        removed_bytes: u64,
        issue_count: u64,
        total_files: u64,
        total_bytes: u64,
    },
    Issue {
        operation_id: String,
        issue: ScanIssue,
    },
    Completed {
        operation_id: String,
        removed_files: u64,
        removed_bytes: u64,
        issue_count: u64,
    },
    Cancelled {
        operation_id: String,
        removed_files: u64,
        removed_bytes: u64,
        issue_count: u64,
    },
    Failed {
        operation_id: String,
        code: String,
        message: String,
    },
}

#[derive(Clone, Debug)]
pub struct ScanError {
    pub code: String,
    pub message: String,
    pub retry_details: Option<CatalogReadRetryDetails>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CatalogReadRetryDetails {
    pub operation: CatalogReadRetryOperation,
    pub attempts: u32,
    pub elapsed_ms: u64,
    pub cause: CatalogReadRetryCause,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CatalogReadRetryOperation {
    SessionValidation,
    CatalogSnapshot,
    CatalogSnapshotAroundLocation,
    CatalogSnapshotAroundAsset,
    GalleryTimeline,
    GalleryLayoutManifest,
    LibraryFolders,
    CatalogAssetById,
    WatcherGapAuthorityCount,
    ActiveInventoryRunCount,
    ActiveWatcherGapAuthority,
    IncrementalLocation,
    CompletedPersistentJournalRange,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CatalogReadRetryCause {
    FileLockingProtocolFailed,
}

impl ScanError {
    pub fn new(code: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
            retry_details: None,
        }
    }

    pub(crate) fn with_retry_details(mut self, details: CatalogReadRetryDetails) -> Self {
        self.retry_details = Some(details);
        self
    }
}

impl Display for ScanError {
    fn fmt(&self, formatter: &mut Formatter<'_>) -> std::fmt::Result {
        write!(formatter, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for ScanError {}

#[derive(Clone, Debug)]
pub struct DiscoveredFile {
    pub source_root_path: String,
    pub absolute_path: String,
    pub relative_path: String,
    pub file_size: u64,
    pub created_unix_ms: Option<i64>,
    pub modified_unix_ms: i64,
    pub file_identity: Option<FileIdentityEvidence>,
    pub source_revision: Option<SourceRevisionEvidence>,
    /// Zero until a catalog publication allocates a catalog-wide generation.
    pub source_generation: u64,
    pub issues: Vec<ScanIssue>,
}

#[derive(Clone, Debug)]
pub struct PreviewArtifact {
    pub artifact_key: String,
    pub algorithm_id: String,
    pub algorithm_version: u32,
    pub orientation_contract: String,
    pub size_bucket: u32,
    pub path: String,
    pub byte_size: u64,
    pub encoded_width: u32,
    pub encoded_height: u32,
    pub width: u32,
    pub height: u32,
}

#[derive(Debug)]
pub(crate) struct PreviewMaterialization {
    pub artifact: PreviewArtifact,
    pub staged_path: Option<String>,
    pub reserved_bytes: u64,
    pub replace_existing: bool,
}

#[derive(Clone, Debug)]
pub struct PreviewReclamationCandidate {
    pub artifact_key: String,
    pub path: String,
}

#[derive(Clone, Debug)]
pub struct ExpectedFileState {
    pub absolute_path: String,
    pub file_size: u64,
    pub modified_unix_ms: i64,
    pub file_identity: Option<FileIdentityEvidence>,
    pub source_revision: Option<SourceRevisionEvidence>,
}
