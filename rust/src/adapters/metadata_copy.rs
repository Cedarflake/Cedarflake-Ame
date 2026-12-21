use img_parts::Bytes;

use crate::domain::file_operations::{FileOperationIssue, FileOperationIssueKind as Kind};
use crate::domain::media_metadata::PhotoMetadataEdit;

mod fields;
mod jpeg;
mod png;
#[cfg(test)]
mod tests;

pub(super) const MAX_SOURCE: u64 = 64 * 1024 * 1024;
type EditResult<T> = Result<T, FileOperationIssue>;

fn issue(kind: Kind, message: &str) -> FileOperationIssue {
    FileOperationIssue::new(kind, message)
}
fn invalid() -> FileOperationIssue {
    issue(
        Kind::MetadataInvalid,
        "Cannot safely rewrite the metadata of this image",
    )
}
pub(super) fn unsupported() -> FileOperationIssue {
    issue(
        Kind::MetadataUnsupported,
        "Metadata copies require a single JPEG or static PNG up to 64 MiB",
    )
}

pub(super) struct EditedPhoto {
    parts: Vec<Bytes>,
    pub(super) length: u64,
    pub(super) unchanged: bool,
}

impl EditedPhoto {
    pub(super) fn chunks(&self) -> impl Iterator<Item = &[u8]> {
        self.parts.iter().flat_map(|block| block.chunks(128 * 1024))
    }
}

pub(super) fn prepare(data: Vec<u8>, edit: &PhotoMetadataEdit) -> EditResult<EditedPhoto> {
    if data.len() as u64 > MAX_SOURCE {
        return Err(unsupported());
    }
    let data = Bytes::from(data);
    let parts = if data.starts_with(&[0xff, 0xd8]) {
        jpeg::edit(data.clone(), edit)?
    } else if data.starts_with(png::SIGNATURE) {
        png::edit(data.clone(), edit)?
    } else {
        return Err(unsupported());
    };
    let length = parts.iter().map(|part| part.len() as u64).sum();
    let unchanged = length == data.len() as u64
        && parts
            .iter()
            .try_fold(data.as_ref(), |rest, part| rest.strip_prefix(part.as_ref()))
            .is_some();
    Ok(EditedPhoto {
        parts,
        length,
        unchanged,
    })
}
