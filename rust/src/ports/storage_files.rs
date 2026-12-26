use std::path::{Path, PathBuf};

use crate::domain::{ScanError, StorageConfiguration};

pub(crate) trait StorageFiles {
    /// An inconclusive probe cannot grant cleanup, relocation or registration authority.
    fn database_exists(&self, path: &Path) -> Result<bool, ScanError>;
    fn resolve_directory_prefix(&self, path: &Path) -> Result<PathBuf, ScanError>;
    fn prepare_directories(&self, configured: &StorageConfiguration) -> Result<(), ScanError>;
    fn catalog_usage(&self, path: &Path) -> u64;
    fn catalog_file_bytes(&self, path: &Path) -> Option<u64>;
    fn catalog_key(&self, path: &Path) -> PathBuf;
}
