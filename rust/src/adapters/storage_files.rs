use std::fs;
use std::path::{Path, PathBuf};

use crate::domain::{ScanError, StorageConfiguration};
use crate::ports::storage_files::StorageFiles;

pub(crate) struct LocalStorageFiles;

impl StorageFiles for LocalStorageFiles {
    fn database_exists(&self, path: &Path) -> Result<bool, ScanError> {
        path.try_exists()
            .map_err(|error| resolution_failed(path, error))
    }

    fn resolve_directory_prefix(&self, path: &Path) -> Result<PathBuf, ScanError> {
        let mut existing = path;
        while !existing
            .try_exists()
            .map_err(|error| resolution_failed(path, error))?
        {
            existing = existing
                .parent()
                .ok_or_else(|| resolution_failed(path, "no existing ancestor"))?;
        }
        let resolved =
            fs::canonicalize(existing).map_err(|error| resolution_failed(path, error))?;
        let suffix = path
            .strip_prefix(existing)
            .map_err(|error| resolution_failed(path, error))?;
        Ok(resolved.join(suffix))
    }

    fn prepare_directories(&self, configured: &StorageConfiguration) -> Result<(), ScanError> {
        if let Some(parent) = Path::new(&configured.catalog_path).parent() {
            fs::create_dir_all(parent).map_err(|error| {
                ScanError::new(
                    "configured_catalog_directory_unavailable",
                    format!("Could not prepare the configured catalog directory: {error}"),
                )
            })?;
        }
        fs::create_dir_all(&configured.preview_root).map_err(|error| {
            ScanError::new(
                "configured_preview_directory_unavailable",
                format!("Could not prepare the configured preview directory: {error}"),
            )
        })?;
        Ok(())
    }

    fn catalog_usage(&self, path: &Path) -> u64 {
        let Some(file_name) = path.file_name() else {
            return 0;
        };
        let mut bytes = 0_u64;
        for suffix in ["", "-wal", "-shm"] {
            let mut name = file_name.to_os_string();
            name.push(suffix);
            if let Ok(metadata) = fs::metadata(path.with_file_name(name)) {
                bytes = bytes.saturating_add(metadata.len());
            }
        }
        bytes
    }

    fn catalog_file_bytes(&self, path: &Path) -> Option<u64> {
        fs::metadata(path)
            .ok()
            .filter(|entry| entry.is_file())
            .map(|entry| entry.len())
    }

    fn catalog_key(&self, path: &Path) -> PathBuf {
        fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf())
    }
}

fn resolution_failed(path: &Path, error: impl std::fmt::Display) -> ScanError {
    ScanError::new(
        "storage_path_resolution_failed",
        format!(
            "Could not resolve the storage path {}: {error}",
            path.display()
        ),
    )
}
