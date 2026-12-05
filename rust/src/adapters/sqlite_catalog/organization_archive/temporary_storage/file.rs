use std::ffi::{CStr, CString, c_void};
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::PathBuf;
use std::ptr;
use std::rc::Rc;

use rusqlite::ffi;

use super::vfs::{Context, Registration};

#[repr(C)]
pub(super) struct WrappedFile {
    base: ffi::sqlite3_file,
    state: *mut FileState,
}

struct FileState {
    native: *mut ffi::sqlite3_file,
    owner: Rc<Registration>,
    _filename: Option<Filename>,
    shm_path: Option<PathBuf>,
}

struct Filename(ffi::sqlite3_filename);

struct PendingFile(*mut ffi::sqlite3_file);

impl Drop for PendingFile {
    fn drop(&mut self) {
        // SAFETY: This guard owns the initialized native allocation until open transfers it.
        unsafe {
            if !(*self.0).pMethods.is_null()
                && let Some(close) = (*(*self.0).pMethods).xClose
            {
                close(self.0);
            }
            ffi::sqlite3_free(self.0.cast());
        }
    }
}

impl Drop for Filename {
    fn drop(&mut self) {
        // SAFETY: This filename was allocated by sqlite3_create_filename and native close has finished.
        unsafe { ffi::sqlite3_free_filename(self.0) };
    }
}

fn guarded(action: impl FnOnce() -> i32) -> i32 {
    catch_unwind(AssertUnwindSafe(action)).unwrap_or(ffi::SQLITE_IOERR)
}

// SAFETY: SQLite reserves szOsFile bytes and invokes this callback through the registered VFS.
// Native allocation and filename ownership transfer only after a successful open.
pub(super) unsafe extern "C" fn open(
    vfs: *mut ffi::sqlite3_vfs,
    name: ffi::sqlite3_filename,
    output: *mut ffi::sqlite3_file,
    flags: i32,
    out_flags: *mut i32,
) -> i32 {
    guarded(|| unsafe {
        (*output).pMethods = ptr::null();
        let context = &*(*vfs).pAppData.cast::<Context>();
        let Some(owner) = context.owner.borrow().upgrade() else {
            return ffi::SQLITE_CANTOPEN;
        };
        let temporary = name.is_null() || flags & ffi::SQLITE_OPEN_DELETEONCLOSE != 0;
        let filename = if temporary {
            let index = context.next_file.get();
            let Some(next) = index.checked_add(1) else {
                return ffi::SQLITE_FULL;
            };
            context.next_file.set(next);
            let path = context
                .directory
                .path()
                .join(format!("spill-{index}.sqlite"));
            let Some(path) = path.to_str() else {
                return ffi::SQLITE_CANTOPEN;
            };
            let Ok(path) = CString::new(path) else {
                return ffi::SQLITE_CANTOPEN;
            };
            let filename = ffi::sqlite3_create_filename(
                path.as_ptr(),
                c"".as_ptr(),
                c"".as_ptr(),
                0,
                ptr::null_mut(),
            );
            if filename.is_null() {
                return ffi::SQLITE_NOMEM;
            }
            Some(Filename(filename))
        } else {
            None
        };
        let native_name = filename.as_ref().map_or(name, |filename| filename.0);
        let native_size = (*context.parent).szOsFile;
        if native_size < std::mem::size_of::<ffi::sqlite3_file>() as i32 {
            return ffi::SQLITE_CANTOPEN;
        }
        let native = ffi::sqlite3_malloc64(native_size as u64).cast::<ffi::sqlite3_file>();
        if native.is_null() {
            return ffi::SQLITE_NOMEM;
        }
        ptr::write_bytes(native.cast::<u8>(), 0, native_size as usize);
        let pending = PendingFile(native);
        let native_open = || match (*context.parent).xOpen {
            Some(callback) => callback(context.parent, native_name, native, flags, out_flags),
            None => ffi::SQLITE_CANTOPEN,
        };
        let result = if temporary {
            context.budget.invalidate();
            context
                .budget
                .with_growth(context.budget.growth(0, 1), native_open)
        } else {
            native_open()
        };
        if result != ffi::SQLITE_OK {
            return result;
        }
        let shm_path = if flags & ffi::SQLITE_OPEN_MAIN_DB != 0 && !native_name.is_null() {
            CStr::from_ptr(native_name)
                .to_str()
                .ok()
                .map(|name| PathBuf::from(format!("{name}-shm")))
        } else {
            None
        };
        output.cast::<WrappedFile>().write(WrappedFile {
            base: ffi::sqlite3_file { pMethods: &METHODS },
            state: Box::into_raw(Box::new(FileState {
                native,
                owner,
                _filename: filename,
                shm_path,
            })),
        });
        std::mem::forget(pending);
        ffi::SQLITE_OK
    })
}

// SAFETY: Only successful opens install METHODS and their initialized, uniquely owned state.
unsafe fn state<'a>(file: *mut ffi::sqlite3_file) -> &'a FileState {
    unsafe { &*(*file.cast::<WrappedFile>()).state }
}

unsafe extern "C" fn close(file: *mut ffi::sqlite3_file) -> i32 {
    guarded(|| unsafe {
        let wrapped = &mut *file.cast::<WrappedFile>();
        let state = Box::from_raw(wrapped.state);
        wrapped.state = ptr::null_mut();
        wrapped.base.pMethods = ptr::null();
        let result = (*(*state.native).pMethods)
            .xClose
            .map_or(ffi::SQLITE_IOERR_CLOSE, |close| close(state.native));
        ffi::sqlite3_free(state.native.cast());
        state.owner.context.budget.invalidate();
        result
    })
}

unsafe fn growing(file: *mut ffi::sqlite3_file, end: i64, write: impl FnOnce() -> i32) -> i32 {
    unsafe {
        let state = state(file);
        let mut current = 0_i64;
        let result = (*(*state.native).pMethods)
            .xFileSize
            .map_or(ffi::SQLITE_IOERR_FSTAT, |size| {
                size(state.native, &mut current)
            });
        if result != ffi::SQLITE_OK {
            return result;
        }
        if current < 0 || end < 0 {
            return ffi::SQLITE_IOERR;
        }
        let budget = &state.owner.context.budget;
        budget.with_growth(budget.growth(current as u64, end as u64), write)
    }
}

unsafe extern "C" fn write(
    file: *mut ffi::sqlite3_file,
    data: *const c_void,
    amount: i32,
    offset: i64,
) -> i32 {
    guarded(|| unsafe {
        let Some(end) = offset.checked_add(i64::from(amount)) else {
            return ffi::SQLITE_FULL;
        };
        if amount < 0 || offset < 0 {
            return ffi::SQLITE_IOERR_WRITE;
        }
        let state = state(file);
        growing(file, end, || {
            (*(*state.native).pMethods)
                .xWrite
                .map_or(ffi::SQLITE_IOERR_WRITE, |write| {
                    write(state.native, data, amount, offset)
                })
        })
    })
}

unsafe extern "C" fn truncate(file: *mut ffi::sqlite3_file, size: i64) -> i32 {
    guarded(|| unsafe {
        let state = state(file);
        let result = growing(file, size, || {
            (*(*state.native).pMethods)
                .xTruncate
                .map_or(ffi::SQLITE_IOERR_TRUNCATE, |truncate| {
                    truncate(state.native, size)
                })
        });
        state.owner.context.budget.invalidate();
        result
    })
}

unsafe extern "C" fn control(file: *mut ffi::sqlite3_file, op: i32, argument: *mut c_void) -> i32 {
    // Preallocation is advisory; native chunk rounding must not allocate outside checked writes.
    if matches!(
        op,
        ffi::SQLITE_FCNTL_SIZE_HINT | ffi::SQLITE_FCNTL_CHUNK_SIZE
    ) {
        return ffi::SQLITE_OK;
    }
    unsafe {
        let state = state(file);
        (*(*state.native).pMethods)
            .xFileControl
            .map_or(ffi::SQLITE_NOTFOUND, |control| {
                control(state.native, op, argument)
            })
    }
}

unsafe extern "C" fn characteristics(file: *mut ffi::sqlite3_file) -> i32 {
    unsafe {
        let state = state(file);
        (*(*state.native).pMethods)
            .xDeviceCharacteristics
            .map_or(0, |get| get(state.native))
            & !ffi::SQLITE_IOCAP_BATCH_ATOMIC
    }
}

unsafe extern "C" fn shm_map(
    file: *mut ffi::sqlite3_file,
    page: i32,
    size: i32,
    extend: i32,
    output: *mut *mut c_void,
) -> i32 {
    guarded(|| unsafe {
        let state = state(file);
        let Some(map) = (*(*state.native).pMethods).xShmMap else {
            return ffi::SQLITE_IOERR_SHMMAP;
        };
        if extend == 0 {
            return map(state.native, page, size, extend, output);
        }
        if page < 0 || size < 0 {
            return ffi::SQLITE_IOERR_SHMSIZE;
        }
        let current = match state
            .shm_path
            .as_ref()
            .map(|path| std::fs::File::open(path).and_then(|file| file.metadata()))
        {
            Some(Ok(metadata)) => metadata.len(),
            Some(Err(cause)) if cause.kind() == std::io::ErrorKind::NotFound => 0,
            _ => return ffi::SQLITE_IOERR_SHMSIZE,
        };
        let requested = (page as u64 + 1) * size as u64;
        let budget = &state.owner.context.budget;
        let result = budget.with_growth(budget.growth(current, requested), || {
            map(state.native, page, size, extend, output)
        });
        budget.invalidate();
        result
    })
}

// SAFETY: These callbacks forward unchanged arguments to the live native file owned by the wrapper.
macro_rules! forward {
    ($name:ident, $method:ident, ($($arg:ident: $ty:ty),*) -> $ret:ty, $fallback:expr) => {
        unsafe extern "C" fn $name(file: *mut ffi::sqlite3_file, $($arg: $ty),*) -> $ret {
            unsafe {
                let state = state(file);
                (*(*state.native).pMethods).$method.map_or_else(|| $fallback, |callback| callback(state.native, $($arg),*))
            }
        }
    };
}
forward!(read, xRead, (data: *mut c_void, amount: i32, offset: i64) -> i32, ffi::SQLITE_IOERR_READ);
forward!(sync, xSync, (flags: i32) -> i32, ffi::SQLITE_IOERR_FSYNC);
forward!(size, xFileSize, (output: *mut i64) -> i32, ffi::SQLITE_IOERR_FSTAT);
forward!(lock, xLock, (level: i32) -> i32, ffi::SQLITE_IOERR_LOCK);
forward!(unlock, xUnlock, (level: i32) -> i32, ffi::SQLITE_IOERR_UNLOCK);
forward!(reserved_lock, xCheckReservedLock, (output: *mut i32) -> i32, ffi::SQLITE_IOERR_CHECKRESERVEDLOCK);
forward!(sector_size, xSectorSize, () -> i32, 4096);
forward!(shm_lock, xShmLock, (offset: i32, count: i32, flags: i32) -> i32, ffi::SQLITE_IOERR_SHMLOCK);
forward!(shm_barrier, xShmBarrier, () -> (), ());
forward!(shm_unmap, xShmUnmap, (delete: i32) -> i32, ffi::SQLITE_OK);

unsafe extern "C" fn fetch(
    _: *mut ffi::sqlite3_file,
    _: i64,
    _: i32,
    output: *mut *mut c_void,
) -> i32 {
    // SAFETY: SQLite supplies this output pointer; a null mapping requests ordinary xRead calls.
    unsafe {
        *output = ptr::null_mut();
    }
    ffi::SQLITE_OK
}

unsafe extern "C" fn unfetch(_: *mut ffi::sqlite3_file, _: i64, _: *mut c_void) -> i32 {
    ffi::SQLITE_OK
}

static METHODS: ffi::sqlite3_io_methods = ffi::sqlite3_io_methods {
    iVersion: 3,
    xClose: Some(close),
    xRead: Some(read),
    xWrite: Some(write),
    xTruncate: Some(truncate),
    xSync: Some(sync),
    xFileSize: Some(size),
    xLock: Some(lock),
    xUnlock: Some(unlock),
    xCheckReservedLock: Some(reserved_lock),
    xFileControl: Some(control),
    xSectorSize: Some(sector_size),
    xDeviceCharacteristics: Some(characteristics),
    xShmMap: Some(shm_map),
    xShmLock: Some(shm_lock),
    xShmBarrier: Some(shm_barrier),
    xShmUnmap: Some(shm_unmap),
    xFetch: Some(fetch),
    xUnfetch: Some(unfetch),
};
