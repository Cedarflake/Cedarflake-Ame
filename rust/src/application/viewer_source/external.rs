use super::ViewerSourceLease;
use crate::domain::{AssetLocationView, FileIdentityEvidence, ScanError};

#[derive(Clone, Debug)]
pub struct ExternalPhoto {
    pub asset: AssetLocationView,
    pub directory_identity: FileIdentityEvidence,
}

#[derive(Debug)]
pub struct ViewerNeighbors {
    pub paths: Vec<String>,
    pub selected: u32,
    pub first_index: u64,
    pub total: u64,
}

#[cfg(windows)]
pub(crate) use local::{acquire, inspect, neighbors};

#[cfg(windows)]
mod local {
    use std::collections::BTreeSet;
    use std::path::{Component, Path, Prefix};

    use super::super::{
        ACTIVE_SOURCE_LEASES, MAX_ENCODED_SOURCE_BYTES, MAX_SOURCE_PATH_COMPONENTS,
        MAX_SOURCE_PATH_UNITS, SourceLeaseAdmission, acquire_guard,
    };
    use super::*;

    use crate::domain::PreviewStatus;
    use crate::ports::viewer_directory::ViewerDirectory;

    fn open_directory(parent: &str) -> Result<impl ViewerDirectory, ScanError> {
        crate::adapters::PublicationGuardedFileDiscovery::new_metadata_inventory_source_guard(
            parent, None,
        )
    }

    const EACH_SIDE: usize = 32;

    fn unavailable() -> ScanError {
        ScanError::new(
            "external_photo_unavailable",
            "The requested local image is unavailable",
        )
    }

    fn split(path: &str) -> Result<(&str, &str), ScanError> {
        let file = Path::new(path);
        let mut parts = file.components();
        if path.encode_utf16().count() > MAX_SOURCE_PATH_UNITS
            || path.contains('\0')
            || !matches!(parts.next(), Some(Component::Prefix(prefix)) if matches!(prefix.kind(), Prefix::Disk(_)))
            || parts.next() != Some(Component::RootDir)
            || parts.clone().count() > MAX_SOURCE_PATH_COMPONENTS
            || parts.any(|part| !matches!(part, Component::Normal(value) if value.to_str().is_some_and(|name| !name.contains(':'))))
        {
            return Err(unavailable());
        }
        let parent = file
            .parent()
            .and_then(Path::to_str)
            .ok_or_else(unavailable)?;
        let name = file
            .file_name()
            .and_then(|value| value.to_str())
            .ok_or_else(unavailable)?;
        Ok((parent, name))
    }

    pub(crate) fn inspect(path: &str) -> Result<ExternalPhoto, ScanError> {
        let (parent, name) = split(path)?;
        let directory = open_directory(parent)?;
        let (file, media, directory_identity) =
            directory.inspect_image(name, MAX_ENCODED_SOURCE_BYTES)?;
        let location_id = format!("external-{}", blake3::hash(file.absolute_path.as_bytes()));
        Ok(ExternalPhoto {
            asset: AssetLocationView {
                asset_id: location_id.clone(),
                location_id,
                root_id: format!("external-{}", directory_identity.value),
                scan_id: "external".into(),
                absolute_path: file.absolute_path,
                display_path: path.to_owned(),
                relative_path: file.relative_path,
                preview_path: String::new(),
                file_size: file.file_size,
                created_unix_ms: file.created_unix_ms,
                modified_unix_ms: file.modified_unix_ms,
                file_identity: file.file_identity,
                source_revision: file.source_revision,
                source_generation: 0,
                width: media.width,
                height: media.height,
                preview_status: PreviewStatus::Pending,
                preview_issue_code: None,
                preview_issue_message: None,
                metadata_engine_id: media.metadata.engine_id,
                metadata_engine_version: media.metadata.engine_version,
                camera: media.metadata.camera,
                capture_time: media.metadata.capture_time,
            },
            directory_identity,
        })
    }

    pub(crate) fn acquire(photo: &ExternalPhoto) -> Result<ViewerSourceLease, ScanError> {
        let asset = &photo.asset;
        let (parent, name) = split(&asset.display_path)?;
        if asset.file_size == 0
            || asset.file_size > MAX_ENCODED_SOURCE_BYTES
            || asset.file_identity.is_none()
            || asset.source_revision.is_none()
            || asset.relative_path != name
        {
            return Err(unavailable());
        }
        let admission = SourceLeaseAdmission::acquire(&ACTIVE_SOURCE_LEASES)?;
        let (path, guard) = acquire_guard(asset, parent, Some(&photo.directory_identity))?;
        Ok(ViewerSourceLease {
            path,
            _guard: guard,
            _admission: admission,
        })
    }

    pub(crate) fn neighbors(path: &str) -> Result<ViewerNeighbors, ScanError> {
        let (parent, name) = split(path)?;
        let directory = open_directory(parent)?;
        let anchor = (name.to_lowercase(), name.to_owned());
        let mut earlier = BTreeSet::new();
        let mut later = BTreeSet::new();
        let mut preceding = 0;
        let mut total = 1;
        directory.visit_viewer_neighbors(|file| {
            let key = (file.to_lowercase(), file);
            if key.1.eq_ignore_ascii_case(name) {
                return;
            }
            total += 1;
            if key < anchor {
                preceding += 1;
                earlier.insert(key);
                if earlier.len() > EACH_SIDE {
                    earlier.pop_first();
                }
            } else {
                later.insert(key);
                if later.len() > EACH_SIDE {
                    later.pop_last();
                }
            }
        })?;
        let selected = earlier.len() as u32;
        let paths = earlier
            .into_iter()
            .chain([anchor])
            .chain(later)
            .map(|(_, name)| Path::new(parent).join(name).to_string_lossy().into_owned())
            .collect();
        Ok(ViewerNeighbors {
            paths,
            selected,
            first_index: preceding - u64::from(selected),
            total,
        })
    }
}

#[cfg(not(windows))]
pub(crate) fn inspect(_: &str) -> Result<ExternalPhoto, ScanError> {
    Err(unsupported())
}

#[cfg(not(windows))]
pub(crate) fn neighbors(_: &str) -> Result<ViewerNeighbors, ScanError> {
    Err(unsupported())
}

#[cfg(not(windows))]
pub(crate) fn acquire(_: &ExternalPhoto) -> Result<ViewerSourceLease, ScanError> {
    Err(unsupported())
}

#[cfg(not(windows))]
fn unsupported() -> ScanError {
    ScanError::new(
        "viewer_source_platform_unsupported",
        "Opening a local file requires Windows",
    )
}

#[cfg(all(windows, test))]
mod tests;
