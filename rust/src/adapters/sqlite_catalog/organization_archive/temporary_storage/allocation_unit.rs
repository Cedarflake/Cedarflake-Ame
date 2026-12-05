use std::path::Path;

use crate::domain::ScanError;

#[cfg(windows)]
pub(super) fn bytes(directory: &Path) -> Result<u64, ScanError> {
    use std::os::windows::ffi::OsStrExt;
    use windows_sys::Win32::Storage::FileSystem::{GetDiskFreeSpaceW, GetVolumePathNameW};

    // GetVolumePathNameW resolves unqualified relative paths against the boot volume.
    let directory = std::path::absolute(directory)
        .map_err(|cause| super::super::error("space_unavailable", cause.to_string()))?;
    let directory: Vec<u16> = directory.as_os_str().encode_wide().chain(Some(0)).collect();
    let mut volume = vec![0_u16; 32_768];
    let (mut sectors, mut sector_bytes, mut free, mut total) = (0, 0, 0, 0);
    // SAFETY: All buffers and outputs are initialized and live for both synchronous calls.
    let succeeded = unsafe {
        GetVolumePathNameW(directory.as_ptr(), volume.as_mut_ptr(), volume.len() as u32) != 0
            && GetDiskFreeSpaceW(
                volume.as_ptr(),
                &mut sectors,
                &mut sector_bytes,
                &mut free,
                &mut total,
            ) != 0
    };
    let bytes = u64::from(sectors) * u64::from(sector_bytes);
    if !succeeded || bytes == 0 {
        return Err(super::super::error(
            "space_unavailable",
            "Could not inspect the catalog volume allocation unit",
        ));
    }
    Ok(bytes)
}

#[cfg(not(windows))]
pub(super) fn bytes(_: &Path) -> Result<u64, ScanError> {
    Ok(4096)
}
