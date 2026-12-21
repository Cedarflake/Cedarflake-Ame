use std::fs::File;
use std::io::{self, Read, Seek};
use std::os::windows::ffi::OsStrExt;
use std::os::windows::io::{AsRawHandle, FromRawHandle, OwnedHandle};
use std::path::Path;
use std::ptr::{null, null_mut};

use windows_sys::Win32::Foundation::{GENERIC_READ, GENERIC_WRITE, INVALID_HANDLE_VALUE};
use windows_sys::Win32::Storage::FileSystem::{
    CommitTransaction, CreateFileTransactedW, CreateTransaction, FILE_FLAG_OPEN_NO_RECALL,
    FILE_FLAG_OPEN_REPARSE_POINT, FILE_STANDARD_INFO, FileStandardInfo,
    GetFileInformationByHandleEx, OPEN_EXISTING, RollbackTransaction,
};

use crate::adapters::local_files::revalidate_open_preview_source;
use crate::adapters::metadata_copy::EditedPhoto;
use crate::domain::file_operations::{
    FileOperationIssue, FileOperationIssueKind as Kind, FileOperationReceipt,
    FileOperationRecovery, FileOperationRequest, FileOperationResult,
};
use crate::ports::file_operations::FileOperationControl;

use super::scope::{OperationScope, inspect_guarded};
use super::{cancelled, metadata};

pub(super) fn update(
    request: &FileOperationRequest,
    scope: &OperationScope,
    control: &FileOperationControl,
) -> FileOperationResult {
    let edit = request
        .metadata_edit
        .as_ref()
        .ok_or_else(|| FileOperationIssue::new(Kind::InvalidRequest, "Missing metadata change"))?;
    let expected = &request.source.state;
    let transaction = OriginalTransaction::begin()?;
    let mut file = transaction.open(&scope.source.operation_path(&scope.source_name))?;
    revalidate_open_preview_source(&file, expected)
        .map_err(|issue| FileOperationIssue::new(Kind::SourceChanged, issue.message))?;
    require_single_link(&file)?;
    let photo = metadata::prepare(&file, expected.file_size, edit, control)?;
    if photo.unchanged {
        return Ok(FileOperationReceipt {
            destination: Some(request.source.clone()),
            recovery: FileOperationRecovery::None,
        });
    }
    file.rewind().map_err(metadata::failed)?;
    metadata::write(&mut file, &photo, control)?;
    file.set_len(photo.length).map_err(metadata::failed)?;
    file.sync_all().map_err(metadata::failed)?;
    drop(file);
    if control.is_cancelled() {
        return Err(cancelled());
    }
    transaction.commit()?;

    // From this point a failed observation is not permission to repeat the edit.
    let observed = inspect_guarded(&scope.source, &request.source.parent, &scope.source_name)
        .map_err(|error| FileOperationIssue::new(Kind::OutcomeUnknown, error.message))?;
    if observed.state.file_identity != expected.file_identity
        || observed.state.file_size != photo.length
    {
        return Err(FileOperationIssue::new(
            Kind::OutcomeUnknown,
            "Updated original changed",
        ));
    }
    let mut held = scope
        .source
        .open_operation_source(&scope.source_name, &observed.state, false)
        .map_err(unknown)?;
    verify_content(&mut held, &photo).map_err(unknown)?;
    Ok(FileOperationReceipt {
        destination: Some(observed),
        recovery: FileOperationRecovery::None,
    })
}

fn verify_content(file: &mut File, photo: &EditedPhoto) -> io::Result<()> {
    let mut buffer = Vec::new();
    for part in photo.chunks() {
        buffer.resize(part.len(), 0);
        file.read_exact(&mut buffer)?;
        if buffer != part {
            return Err(io::Error::other(
                "The saved image differs from the approved edit",
            ));
        }
    }
    Ok(())
}

fn require_single_link(file: &File) -> Result<(), FileOperationIssue> {
    let mut info = FILE_STANDARD_INFO::default();
    // SAFETY: ADR 0047. The exclusive file and matching fixed-size output are live throughout.
    let ok = unsafe {
        GetFileInformationByHandleEx(
            file.as_raw_handle(),
            FileStandardInfo,
            std::ptr::from_mut(&mut info).cast(),
            size_of::<FILE_STANDARD_INFO>() as u32,
        )
    };
    if ok == 0 {
        return Err(unavailable());
    }
    if info.NumberOfLinks != 1 || info.Directory || info.DeletePending {
        return Err(FileOperationIssue::new(
            Kind::OriginalUpdateUnavailable,
            "An original update requires one file with a single link",
        ));
    }
    Ok(())
}

struct OriginalTransaction {
    handle: OwnedHandle,
    committed: bool,
}

impl OriginalTransaction {
    fn begin() -> Result<Self, FileOperationIssue> {
        // SAFETY: ADR 0047. All optional arguments are null. Transfer the valid handle once.
        let handle = unsafe {
            let raw = CreateTransaction(null_mut(), null_mut(), 0, 0, 0, 0, null());
            if raw == INVALID_HANDLE_VALUE {
                return Err(unavailable());
            }
            OwnedHandle::from_raw_handle(raw)
        };
        Ok(Self {
            handle,
            committed: false,
        })
    }

    fn open(&self, path: &Path) -> Result<File, FileOperationIssue> {
        let name: Vec<_> = path.as_os_str().encode_wide().chain([0]).collect();
        // SAFETY: ADR 0047. The pinned path is NUL-terminated. The transaction remains
        // live for the exclusive file's lifetime. Only the existing file can be opened.
        unsafe {
            let raw = CreateFileTransactedW(
                name.as_ptr(),
                GENERIC_READ | GENERIC_WRITE,
                0,
                null(),
                OPEN_EXISTING,
                FILE_FLAG_OPEN_NO_RECALL | FILE_FLAG_OPEN_REPARSE_POINT,
                null_mut(),
                self.handle.as_raw_handle(),
                null(),
                null(),
            );
            if raw == INVALID_HANDLE_VALUE {
                return Err(unavailable());
            }
            Ok(File::from_raw_handle(raw))
        }
    }

    fn commit(mut self) -> Result<(), FileOperationIssue> {
        // SAFETY: ADR 0047. The file is closed and this transaction is exclusively owned.
        if unsafe { CommitTransaction(self.handle.as_raw_handle()) } == 0 {
            return Err(unknown(io::Error::last_os_error()));
        }
        self.committed = true;
        Ok(())
    }
}

impl Drop for OriginalTransaction {
    fn drop(&mut self) {
        if !self.committed {
            // SAFETY: ADR 0047. Only our own uncommitted transaction is rolled back.
            // Closing the last transaction handle also aborts uncommitted changes.
            unsafe { RollbackTransaction(self.handle.as_raw_handle()) };
        }
    }
}

fn unavailable() -> FileOperationIssue {
    FileOperationIssue::new(
        Kind::OriginalUpdateUnavailable,
        io::Error::last_os_error().to_string(),
    )
}

fn unknown(error: io::Error) -> FileOperationIssue {
    FileOperationIssue::new(Kind::OutcomeUnknown, error.to_string())
}

#[test]
#[ignore = "requires guest-local Windows Sandbox fixtures on a transaction-capable NTFS volume"]
fn file_operation_sandbox_metadata_interrupted_write_preserves_the_original() {
    use std::io::Write;

    assert!(
        std::env::var("USERNAME").is_ok_and(|name| name.eq_ignore_ascii_case("WDAGUtilityAccount"))
    );
    let fixture = tempfile::tempdir().unwrap();
    let path = fixture.path().join("photo.jpg");
    std::fs::write(&path, b"original photo content").unwrap();
    {
        let transaction = OriginalTransaction::begin().unwrap();
        let mut file = transaction.open(&path).unwrap();
        file.write_all(b"partial").unwrap();
        file.set_len(7).unwrap();
        file.sync_all().unwrap();
    }
    assert_eq!(std::fs::read(&path).unwrap(), b"original photo content");
    assert_eq!(std::fs::read_dir(fixture.path()).unwrap().count(), 1);
}
