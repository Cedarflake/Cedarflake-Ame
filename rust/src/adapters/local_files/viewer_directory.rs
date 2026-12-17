use super::media_signature::has_image_extension;
use super::{
    MetadataInventoryPlaceholderState, PublicationGuardedFileDiscovery, ReparseKind, ScanError,
    entry_reparse_evidence,
};

use crate::adapters::LocalMediaInspector;
use crate::domain::{
    DiscoveredFile, ExpectedFileState, FileIdentityEvidence, FileVisitOutcome, MediaInspection,
    ScanIssue,
};
use crate::ports::media_inspection::GuardedMediaInspector;
use crate::ports::viewer_directory::ViewerDirectory;

fn unavailable() -> ScanError {
    ScanError::new(
        "external_photo_unavailable",
        "The requested local image is unavailable",
    )
}

fn source_error(issue: ScanIssue) -> ScanError {
    ScanError::new("viewer_source_unavailable", issue.code)
}

impl ViewerDirectory for PublicationGuardedFileDiscovery {
    fn inspect_image(
        &self,
        name: &str,
        max_size: u64,
    ) -> Result<(DiscoveredFile, MediaInspection, FileIdentityEvidence), ScanError> {
        let directory_identity = self
            .metadata_inventory_root_identity()?
            .ok_or_else(unavailable)?;
        let file = match self.visit_relative_path(name).outcome {
            FileVisitOutcome::File(file) => file,
            FileVisitOutcome::Issue(issue)
            | FileVisitOutcome::RetryableFile { issue, .. }
            | FileVisitOutcome::TerminalMedia { issue, .. } => return Err(source_error(issue)),
            _ => return Err(unavailable()),
        };
        if file.file_size == 0
            || file.file_size > max_size
            || file.file_identity.is_none()
            || file.source_revision.is_none()
        {
            return Err(unavailable());
        }
        let media = LocalMediaInspector::new()
            .inspect_with_source(self, &file)
            .map_err(|_| {
                ScanError::new("external_photo_invalid", "The image header is unreadable")
            })?;
        let state = ExpectedFileState {
            absolute_path: file.absolute_path.clone(),
            file_size: file.file_size,
            modified_unix_ms: file.modified_unix_ms,
            file_identity: file.file_identity.clone(),
            source_revision: file.source_revision.clone(),
        };
        self.revalidate_relative_file_state(name, &state)
            .map_err(source_error)?;

        Ok((file, media, directory_identity))
    }

    /// List only directory metadata. Inspect the image itself when it is selected.
    fn visit_viewer_neighbors(&self, mut visit: impl FnMut(String)) -> Result<(), ScanError> {
        let entries = std::fs::read_dir(&self.discovery.canonical_root)
            .map_err(|error| ScanError::new("viewer_directory_failed", error.to_string()))?;
        for result in entries {
            let entry = result
                .map_err(|error| ScanError::new("viewer_directory_failed", error.to_string()))?;
            if !has_image_extension(&entry.path()) {
                continue;
            }
            let Ok(metadata) = entry.metadata() else {
                continue;
            };
            if metadata.is_file()
                && matches!(
                    entry_reparse_evidence(&entry.path(), &metadata),
                    Ok((
                        ReparseKind::None | ReparseKind::CloudFiles,
                        MetadataInventoryPlaceholderState::Available
                    ))
                )
                && let Ok(name) = entry.file_name().into_string()
            {
                visit(name);
            }
        }
        Ok(())
    }
}
