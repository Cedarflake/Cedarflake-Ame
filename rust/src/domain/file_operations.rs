use serde::{Deserialize, Serialize};

use crate::domain::{ExpectedFileState, FileIdentityEvidence};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FileAction {
    Copy,
    Move,
    Rename,
    Recycle,
    DeletePermanently,
    UpdateMetadata,
}

impl FileAction {
    pub(crate) fn validate_metadata(
        self,
        edit: Option<&super::media_metadata::PhotoMetadataEdit>,
    ) -> Result<(), super::ScanError> {
        match edit {
            Some(edit) => edit.validate_for(self),
            None if self == Self::UpdateMetadata => Err(super::ScanError::new(
                "file_metadata_edit_invalid",
                "Updating the original requires an explicit metadata change",
            )),
            None => Ok(()),
        }
    }
}

#[derive(Clone, Debug)]
pub struct FileOperationDirectory {
    pub path: String,
    pub identity: FileIdentityEvidence,
}

#[derive(Clone, Debug)]
pub struct FileOperationSource {
    pub parent: FileOperationDirectory,
    pub state: ExpectedFileState,
}

impl FileOperationSource {
    pub(crate) fn same_version(&self, other: &Self) -> bool {
        self.parent.identity == other.parent.identity
            && self.state.absolute_path == other.state.absolute_path
            && self.state.file_identity == other.state.file_identity
            && self.state.source_revision == other.state.source_revision
            && self.state.file_size == other.state.file_size
            && self.state.modified_unix_ms == other.state.modified_unix_ms
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FileOperationContentProof {
    pub scheme: String,
    pub digest: String,
    pub byte_length: u64,
}

#[derive(Clone, Debug)]
pub struct FileOperationDestination {
    pub directory: FileOperationDirectory,
    pub name: String,
}

#[derive(Clone, Debug)]
pub struct FileOperationRequest {
    pub action: FileAction,
    pub source: FileOperationSource,
    pub destination: Option<FileOperationDestination>,
    pub metadata_edit: Option<super::media_metadata::PhotoMetadataEdit>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FileOperationIssueKind {
    InvalidRequest,
    SourceChanged,
    DestinationChanged,
    Collision,
    Unavailable,
    DifferentVolume,
    Cancelled,
    NativeFailure,
    MetadataUnsupported,
    MetadataInvalid,
    CaptureTimeMissing,
    OutcomeUnknown,
    OriginalUpdateUnavailable,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct FileOperationIssue {
    pub kind: FileOperationIssueKind,
    pub message: String,
}

impl std::fmt::Display for FileOperationIssue {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(formatter, "{:?}: {}", self.kind, self.message)
    }
}

impl std::error::Error for FileOperationIssue {}

impl FileOperationIssue {
    pub(crate) fn new(kind: FileOperationIssueKind, message: impl Into<String>) -> Self {
        Self {
            kind,
            message: message.into(),
        }
    }
}

#[derive(Clone, Debug)]
pub struct FileOperationReceipt {
    pub destination: Option<FileOperationSource>,
    pub recovery: FileOperationRecovery,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FileOperationRecovery {
    None,
    SystemRecycleBin,
}

pub type FileOperationResult = Result<FileOperationReceipt, FileOperationIssue>;
