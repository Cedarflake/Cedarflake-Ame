use std::fmt::{Display, Formatter};

use super::{FileIdentityEvidence, LibraryRootAvailability, SourceRevisionEvidence};

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub struct LibraryRootGeneration(u64);

impl LibraryRootGeneration {
    pub const fn initial() -> Self {
        Self(1)
    }

    pub const fn new(value: u64) -> Option<Self> {
        if value == 0 { None } else { Some(Self(value)) }
    }

    pub const fn value(self) -> u64 {
        self.0
    }

    pub const fn next(self) -> Option<Self> {
        match self.0.checked_add(1) {
            Some(value) => Some(Self(value)),
            None => None,
        }
    }
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub enum LibraryChangeOrigin {
    LiveNotification,
    MetadataInventory,
    StartupCatchUp,
    UserRefresh,
    ConsistencyAudit,
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub enum LibraryChangeLane {
    Live,
    Journal,
    Recovery,
}

impl LibraryChangeOrigin {
    pub const fn lane(self) -> LibraryChangeLane {
        match self {
            Self::LiveNotification => LibraryChangeLane::Live,
            Self::StartupCatchUp => LibraryChangeLane::Journal,
            Self::MetadataInventory | Self::ConsistencyAudit | Self::UserRefresh => {
                LibraryChangeLane::Recovery
            }
        }
    }
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub enum LibraryChangeScope {
    Path,
    Subtree,
    Root,
}

impl LibraryChangeScope {
    pub(crate) fn admits_terminal_path(
        self,
        current: &str,
        previous: Option<&str>,
        path: &str,
    ) -> bool {
        if !is_relative_file_path(path) {
            return false;
        }
        match self {
            Self::Path => path == current,
            Self::Subtree => {
                is_in_subtree(path, current)
                    || previous.is_some_and(|previous| is_in_subtree(path, previous))
            }
            Self::Root => current.is_empty() && previous.is_none(),
        }
    }
}

fn is_relative_file_path(path: &str) -> bool {
    !path.contains(['\0', '\\', ':'])
        && path.split('/').all(|part| !matches!(part, "" | "." | ".."))
}

fn is_in_subtree(path: &str, subtree: &str) -> bool {
    is_relative_file_path(subtree)
        && (path == subtree
            || path
                .strip_prefix(subtree)
                .is_some_and(|suffix| suffix.starts_with('/')))
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub enum LibraryChangeObservationKind {
    Created,
    Modified,
    Removed,
    Renamed { is_reliably_paired: bool },
    DirectoryChanged,
    EvidenceGap,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangeObservation {
    pub root_id: String,
    pub root_generation: LibraryRootGeneration,
    pub sequence: u64,
    pub observed_unix_ms: i64,
    pub kind: LibraryChangeObservationKind,
    pub scope: LibraryChangeScope,
    pub relative_path: String,
    pub previous_relative_path: Option<String>,
    pub origin: LibraryChangeOrigin,
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum LibraryChangeIntentKind {
    Reconcile,
    RenameCandidate,
    FreshnessUnknown,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangeIntent {
    pub root_id: String,
    pub root_generation: LibraryRootGeneration,
    pub kind: LibraryChangeIntentKind,
    pub scope: LibraryChangeScope,
    pub relative_path: String,
    pub previous_relative_path: Option<String>,
    pub origin: LibraryChangeOrigin,
    pub first_observed_unix_ms: i64,
    pub most_recent_observed_unix_ms: i64,
    pub first_sequence: u64,
    pub most_recent_sequence: u64,
    pub coalesced_observation_count: u32,
}

impl LibraryChangeIntent {
    pub(crate) fn is_directory_reconciliation(&self) -> bool {
        self.kind == LibraryChangeIntentKind::Reconcile
            && self.scope == LibraryChangeScope::Subtree
            && !self.relative_path.is_empty()
            && self.previous_relative_path.is_none()
    }
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum LibraryChangeSourceHealth {
    Healthy,
    Starting,
    Degraded,
    Failed,
    Stopped,
    Unsupported,
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum CatalogFreshnessState {
    Synchronized,
    Updating,
    NeedsReconciliation,
    Unavailable,
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum CatalogFreshnessCause {
    NoPendingChanges,
    PendingChanges,
    RootUnavailable,
    ChangeSourceUnhealthy,
    EvidenceGap,
    BoundedCapacityExceeded,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangePlanningContext {
    pub root_id: String,
    pub root_generation: LibraryRootGeneration,
    pub availability: LibraryRootAvailability,
    pub source_health: LibraryChangeSourceHealth,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct LibraryChangePlanningLimits {
    pub max_observations: usize,
    pub max_intents: usize,
}

impl LibraryChangePlanningLimits {
    pub const MAX_OBSERVATIONS: usize = 4096;
    pub const MAX_INTENTS: usize = 1024;
}

impl Default for LibraryChangePlanningLimits {
    fn default() -> Self {
        Self {
            max_observations: Self::MAX_OBSERVATIONS,
            max_intents: Self::MAX_INTENTS,
        }
    }
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq, PartialOrd, Ord)]
pub enum LibraryChangePlanningIssue {
    InvalidRelativePath,
    ObservationLimitExceeded,
    IntentLimitExceeded,
    ChangeEvidenceGap,
    ChangeSourceUnhealthy,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangePlanningResult {
    pub root_id: String,
    pub root_generation: LibraryRootGeneration,
    pub freshness: CatalogFreshnessState,
    pub freshness_cause: CatalogFreshnessCause,
    pub intents: Vec<LibraryChangeIntent>,
    pub issues: Vec<LibraryChangePlanningIssue>,
    pub received_observation_count: u64,
    pub superseded_observation_count: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangePlanningError {
    pub code: String,
    pub message: String,
}

impl LibraryChangePlanningError {
    pub(crate) fn new(code: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
        }
    }
}

impl Display for LibraryChangePlanningError {
    fn fmt(&self, formatter: &mut Formatter<'_>) -> std::fmt::Result {
        write!(formatter, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for LibraryChangePlanningError {}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangeSourceBatch {
    pub observations: Vec<LibraryChangeObservation>,
    pub health: LibraryChangeSourceHealth,
    pub dropped_observation_count: u64,
    pub ignored_callback_count: u64,
    pub last_issue_code: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangeSourceError {
    pub code: String,
    pub message: String,
    pub is_retryable: bool,
}

impl LibraryChangeSourceError {
    pub(crate) fn new(code: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
            is_retryable: false,
        }
    }

    pub(crate) fn retryable(code: impl Into<String>, message: impl Into<String>) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
            is_retryable: true,
        }
    }
}

impl Display for LibraryChangeSourceError {
    fn fmt(&self, formatter: &mut Formatter<'_>) -> std::fmt::Result {
        write!(formatter, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for LibraryChangeSourceError {}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct LibraryChangeSourceStopReport {
    pub elapsed_millis: u64,
    pub ignored_callback_count: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LibraryChangeObserverPoll {
    pub planning: LibraryChangePlanningResult,
    pub source_health: LibraryChangeSourceHealth,
    pub restart_attempt: u32,
    pub next_restart_unix_ms: Option<i64>,
    pub dropped_observation_count: u64,
    pub ignored_callback_count: u64,
    pub last_source_error_code: Option<String>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct LibraryChangeRestartPolicy {
    pub initial_delay_millis: u64,
    pub maximum_delay_millis: u64,
}

impl Default for LibraryChangeRestartPolicy {
    fn default() -> Self {
        Self {
            initial_delay_millis: 250,
            maximum_delay_millis: 30_000,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ReconciliationFileEvidence {
    pub relative_path: String,
    pub file_size: u64,
    pub modified_unix_ms: i64,
    pub file_identity: Option<FileIdentityEvidence>,
    pub source_revision: Option<SourceRevisionEvidence>,
    /// Catalog-wide monotonic generation. Fresh filesystem observations use zero until publication.
    pub source_generation: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum ReconciliationObservedState {
    Present(ReconciliationFileEvidence),
    Missing {
        relative_path: String,
        is_authoritative: bool,
    },
    RetryableFailure {
        code: String,
    },
    TerminalIssue {
        code: String,
    },
    Skipped {
        code: String,
    },
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum IncrementalReconciliationOutcome {
    Unchanged,
    Added,
    Modified,
    RenamedOrMoved,
    Replaced,
    Removed,
    Skipped,
    RetryableFailure,
    TerminalIssue,
}

#[derive(Clone, Copy, Debug, Hash, PartialEq, Eq)]
pub enum DerivedEvidenceDisposition {
    RetainCompatible,
    InvalidateDerived,
    NoReusableEvidence,
    RemoveFromCurrentProjection,
    PreserveLastTrustworthy,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct IncrementalReconciliationDecision {
    pub outcome: IncrementalReconciliationOutcome,
    pub evidence_disposition: DerivedEvidenceDisposition,
    pub current: Option<ReconciliationFileEvidence>,
    pub issue_code: Option<String>,
}
