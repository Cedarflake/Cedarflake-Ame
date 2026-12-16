use std::fs::{File, OpenOptions};
use std::io::{self, Write};
use std::os::windows::fs::OpenOptionsExt;
use std::os::windows::io::AsRawHandle;
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

use crate::adapters::PublicationGuardedFileDiscovery;
use windows_sys::Win32::Storage::FileSystem::{
    DELETE, FILE_DISPOSITION_INFO, FILE_GENERIC_WRITE, FILE_READ_ATTRIBUTES, FileDispositionInfo,
    SetFileInformationByHandle,
};

/// A private output under an already pinned directory, published only by handle.
pub(super) struct PendingOutput {
    file: File,
    published: bool,
}

impl PendingOutput {
    pub(super) fn create(guard: &PublicationGuardedFileDiscovery) -> io::Result<Self> {
        for _ in 0..16 {
            let path = guard.operation_path(&format!(".Ame-{}.tmp", unique_suffix()));
            match OpenOptions::new()
                .create_new(true)
                .write(true)
                .access_mode(FILE_GENERIC_WRITE | FILE_READ_ATTRIBUTES | DELETE)
                .share_mode(0)
                .open(path)
            {
                Ok(file) => {
                    return Ok(Self {
                        file,
                        published: false,
                    });
                }
                Err(error) if error.kind() == io::ErrorKind::AlreadyExists => continue,
                Err(error) => return Err(error),
            }
        }
        Err(io::Error::other(
            "Could not allocate a unique temporary file",
        ))
    }

    pub(super) fn file(&self) -> &File {
        &self.file
    }

    pub(super) fn publish(&mut self, path: &Path) -> io::Result<()> {
        super::rename::rename(&self.file, path)?;
        self.published = true;
        Ok(())
    }
}

impl Write for PendingOutput {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.file.write(buf)
    }
    fn flush(&mut self) -> io::Result<()> {
        self.file.flush()
    }
}

impl Drop for PendingOutput {
    fn drop(&mut self) {
        if self.published {
            return;
        }
        let disposition = FILE_DISPOSITION_INFO { DeleteFile: true };
        // SAFETY: ADR 0042. Only the exclusive, create-new handle of this unpublished
        // file is disposed. No source handle or previously existing file can reach here.
        unsafe {
            SetFileInformationByHandle(
                self.file.as_raw_handle(),
                FileDispositionInfo,
                std::ptr::from_ref(&disposition).cast(),
                std::mem::size_of_val(&disposition) as u32,
            );
        }
    }
}

pub(super) fn unique_suffix() -> String {
    static NEXT: AtomicU64 = AtomicU64::new(0);
    let time = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    format!("{time}-{}", NEXT.fetch_add(1, Ordering::Relaxed))
}
