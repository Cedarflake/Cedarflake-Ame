use super::ScanError;
use super::file_operations::{FileAction, FileOperationDirectory};

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum FileOrganizationRule {
    #[default]
    Direct,
    Category,
    Album,
    Date,
    Source,
    AlbumYear,
    Template,
}

/// Plain text only. Report labels never contribute to a filesystem path.
#[derive(Clone, Debug)]
#[cfg_attr(test, derive(Default))]
pub struct FileReportLabels {
    pub title: String,
    pub time: String,
    pub folder: String,
    pub selected: String,
    pub intro: String,
    pub source: String,
    pub result: String,
    pub skipped: String,
    pub reason: String,
    pub not_started: String,
    pub renamed: String,
    pub failed: String,
    pub cancelled: String,
    pub pending: String,
    pub copied: String,
    pub unknown: String,
    pub actual: String,
    pub planned: String,
    pub details: String,
    pub missing_date: String,
    pub album_pending: String,
    pub missing_album: String,
    pub multiple_albums: String,
    pub missing_category: String,
    pub missing_folder: String,
    pub unavailable: String,
    pub changed: String,
    pub same_target: String,
    pub invalid_name: String,
    pub invalid_folder: String,
}

#[derive(Clone, Debug)]
pub struct FileExportBatch {
    pub batch_id: String,
    pub authorized_unix_ms: i64,
    pub action: FileAction,
    pub rule: FileOrganizationRule,
    pub selected_files: u64,
    pub root: FileOperationDirectory,
}

pub(crate) mod skip_reason {
    pub(crate) const MISSING_DATE: &str = "export_missing_date";
    pub(crate) const ALBUM_PENDING: &str = "export_album_pending";
    pub(crate) const MISSING_ALBUM: &str = "export_missing_album";
    pub(crate) const MULTIPLE_ALBUMS: &str = "export_multiple_albums";
    pub(crate) const MISSING_CATEGORY: &str = "export_missing_category";
    pub(crate) const MISSING_FOLDER: &str = "export_missing_folder";
    pub(crate) const UNAVAILABLE: &str = "export_unavailable";
    pub(crate) const CHANGED: &str = "export_changed";
    pub(crate) const SAME_TARGET: &str = "export_same_target";
    pub(crate) const INVALID_NAME: &str = "export_invalid_name";
    pub(crate) const INVALID_FOLDER: &str = "export_invalid_folder";
}

#[derive(Clone, Debug)]
pub struct FileExportSkip {
    pub ordinal: u64,
    pub source: String,
    pub reason: String,
}

#[derive(Clone, Debug)]
pub enum FileExportReport {
    Pending,
    NotNeeded,
    Written(String),
    Failed(ScanError),
}

#[derive(Clone, Debug)]
pub struct FileExportRecord {
    pub id: u64,
    pub authorized_at_utc: String,
    pub batch: FileExportBatch,
    pub skipped_files: u64,
    pub report: FileExportReport,
}

#[derive(Clone, Debug)]
pub enum FileOrganizationDestination {
    Direct,
    Folder(String),
    AlbumYear { album: String, year: String },
    Template(Vec<String>),
    Skip(String),
}
