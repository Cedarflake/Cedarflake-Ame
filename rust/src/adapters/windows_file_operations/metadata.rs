use std::fs::File;
use std::io::{Read, Write};
use std::path::Path;

use crate::adapters::local_files::operation_file_identity;
use crate::adapters::{PublicationGuardedFileDiscovery, metadata_copy};
use crate::domain::FileIdentityEvidence;
use crate::domain::file_operations::{FileOperationIssue, FileOperationIssueKind as Kind};
use crate::domain::media_metadata::PhotoMetadataEdit;
use crate::ports::file_operations::FileOperationControl;

use super::pending_output::PendingOutput;

pub(super) fn export(
    source: &File,
    size: u64,
    target: &PublicationGuardedFileDiscovery,
    path: &Path,
    edit: &PhotoMetadataEdit,
    control: &FileOperationControl,
) -> Result<(FileIdentityEvidence, u64), FileOperationIssue> {
    let photo = prepare(source, size, edit, control)?;
    let mut output = PendingOutput::create(target).map_err(failed)?;
    write(&mut output, &photo, control)?;
    output.file().sync_all().map_err(failed)?;
    let identity = operation_file_identity(output.file()).map_err(failed)?;
    if control.is_cancelled() {
        return Err(super::cancelled());
    }
    output.publish(path).map_err(|error| match error.kind() {
        std::io::ErrorKind::AlreadyExists => {
            FileOperationIssue::new(Kind::Collision, error.to_string())
        }
        _ => failed(error),
    })?;
    Ok((identity, photo.length))
}

pub(super) fn prepare(
    mut source: &File,
    size: u64,
    edit: &PhotoMetadataEdit,
    control: &FileOperationControl,
) -> Result<metadata_copy::EditedPhoto, FileOperationIssue> {
    if size == 0 || size > metadata_copy::MAX_SOURCE {
        return Err(metadata_copy::unsupported());
    }
    let mut input = vec![0; size as usize];
    for block in input.chunks_mut(128 * 1024) {
        if control.is_cancelled() {
            return Err(super::cancelled());
        }
        source
            .read_exact(block)
            .map_err(|error| FileOperationIssue::new(Kind::Unavailable, error.to_string()))?;
    }
    let photo = metadata_copy::prepare(input, edit)?;
    if control.is_cancelled() {
        return Err(super::cancelled());
    }
    Ok(photo)
}

pub(super) fn write(
    output: &mut impl Write,
    photo: &metadata_copy::EditedPhoto,
    control: &FileOperationControl,
) -> Result<(), FileOperationIssue> {
    let mut written = 0;
    for block in photo.chunks() {
        if control.is_cancelled() {
            return Err(super::cancelled());
        }
        output.write_all(block).map_err(failed)?;
        written += block.len() as u64;
        control.publish_copy_progress(written, photo.length);
    }
    Ok(())
}

pub(super) fn failed(error: std::io::Error) -> FileOperationIssue {
    FileOperationIssue::new(Kind::NativeFailure, error.to_string())
}
