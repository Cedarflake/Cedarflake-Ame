use std::cell::{Cell, RefCell, UnsafeCell};
use std::ffi::{CString, c_char, c_void};
use std::path::Path;
use std::ptr;
use std::rc::{Rc, Weak};

use rusqlite::ffi;
use tempfile::TempDir;

use crate::domain::ScanError;
use crate::ports::catalog_capacity::CatalogCapacity;

use super::super::{error, io_error};
use super::{allocation_unit, budget::Budget, file};

pub(super) struct Context {
    pub(super) parent: *mut ffi::sqlite3_vfs,
    pub(super) capacity: Rc<dyn CatalogCapacity>,
    pub(super) budget: Budget,
    pub(super) directory: TempDir,
    pub(super) next_file: Cell<u64>,
    pub(super) owner: RefCell<Weak<Registration>>,
}

pub(super) struct Registration {
    vfs: Box<UnsafeCell<ffi::sqlite3_vfs>>,
    name: CString,
    pub(super) context: Box<Context>,
    registered: Cell<bool>,
}

impl Registration {
    pub(super) fn new(
        directory: &Path,
        capacity: Rc<dyn CatalogCapacity>,
    ) -> Result<Rc<Self>, ScanError> {
        let allocation_unit = allocation_unit::bytes(directory)?;
        let directory = tempfile::Builder::new()
            .prefix(".ame-archive-spill-")
            .tempdir_in(directory)
            .map_err(io_error)?;
        let name = CString::new(
            directory
                .path()
                .file_name()
                .and_then(|name| name.to_str())
                .ok_or_else(|| error("staging", "Invalid temporary storage name"))?,
        )
        .map_err(|_| error("staging", "Invalid temporary storage name"))?;
        // SAFETY: SQLite initializes its VFS registry and retains the built-in parent for process life.
        let parent = unsafe { ffi::sqlite3_vfs_find(ptr::null()) };
        if parent.is_null() {
            return Err(error("staging", "SQLite platform storage is unavailable"));
        }
        let mut context = Box::new(Context {
            parent,
            budget: Budget::new(
                directory.path().join("capacity"),
                Rc::clone(&capacity),
                allocation_unit,
            ),
            capacity,
            directory,
            next_file: Cell::new(0),
            owner: RefCell::new(Weak::new()),
        });
        let vfs = ffi::sqlite3_vfs {
            iVersion: 1,
            szOsFile: std::mem::size_of::<file::WrappedFile>() as i32,
            // SAFETY: The built-in parent's pathname bound is immutable after initialization.
            mxPathname: unsafe { (*parent).mxPathname },
            pNext: ptr::null_mut(),
            zName: name.as_ptr(),
            pAppData: (&mut *context as *mut Context).cast(),
            xOpen: Some(file::open),
            xDelete: Some(delete),
            xAccess: Some(access),
            xFullPathname: Some(full_pathname),
            xDlOpen: Some(dl_open),
            xDlError: Some(dl_error),
            xDlSym: Some(dl_sym),
            xDlClose: Some(dl_close),
            xRandomness: Some(randomness),
            xSleep: Some(sleep),
            xCurrentTime: Some(current_time),
            xGetLastError: Some(last_error),
            xCurrentTimeInt64: None,
            xSetSystemCall: None,
            xGetSystemCall: None,
            xNextSystemCall: None,
        };
        let registration = Rc::new(Self {
            vfs: Box::new(UnsafeCell::new(vfs)),
            name,
            context,
            registered: Cell::new(false),
        });
        *registration.context.owner.borrow_mut() = Rc::downgrade(&registration);
        // SAFETY: Both boxed allocations and the name remain stable until the final owner retires.
        let result = unsafe { ffi::sqlite3_vfs_register(registration.vfs.get(), 0) };
        if result != ffi::SQLITE_OK {
            return Err(error("staging", "Could not register archive storage"));
        }
        registration.registered.set(true);
        Ok(registration)
    }

    pub(super) fn name(&self) -> &str {
        // Temporary directory leaf names are generated from the ASCII prefix and random suffix.
        self.name.to_str().expect("generated archive storage name")
    }
}

impl Drop for Registration {
    fn drop(&mut self) {
        if self.registered.get() {
            // SAFETY: Connections and open files retain an Rc; none can remain at this final drop.
            unsafe { ffi::sqlite3_vfs_unregister(self.vfs.get()) };
        }
    }
}

// SAFETY: These callbacks receive only the registered, boxed context. The parent receives its own
// VFS pointer and unchanged SQLite arguments; optional interfaces keep their native fallback.
macro_rules! forward {
    ($name:ident, $method:ident, ($($arg:ident: $ty:ty),*) -> $ret:ty, $fallback:expr) => {
        unsafe extern "C" fn $name(vfs: *mut ffi::sqlite3_vfs, $($arg: $ty),*) -> $ret {
            unsafe {
                let parent = (*( (*vfs).pAppData.cast::<Context>() )).parent;
                match (*parent).$method {
                    Some(callback) => callback(parent, $($arg),*),
                    None => $fallback,
                }
            }
        }
    };
}

type DlSymbol = Option<unsafe extern "C" fn(*mut ffi::sqlite3_vfs, *mut c_void, *const c_char)>;
forward!(delete, xDelete, (name: *const c_char, sync: i32) -> i32, ffi::SQLITE_IOERR_DELETE);
forward!(access, xAccess, (name: *const c_char, flags: i32, out: *mut i32) -> i32, ffi::SQLITE_IOERR_ACCESS);
forward!(full_pathname, xFullPathname, (name: *const c_char, length: i32, out: *mut c_char) -> i32, ffi::SQLITE_CANTOPEN);
forward!(dl_open, xDlOpen, (name: *const c_char) -> *mut c_void, ptr::null_mut());
forward!(dl_error, xDlError, (length: i32, out: *mut c_char) -> (), ());
forward!(dl_sym, xDlSym, (handle: *mut c_void, name: *const c_char) -> DlSymbol, None);
forward!(dl_close, xDlClose, (handle: *mut c_void) -> (), ());
forward!(randomness, xRandomness, (length: i32, out: *mut c_char) -> i32, 0);
forward!(sleep, xSleep, (micros: i32) -> i32, 0);
forward!(current_time, xCurrentTime, (out: *mut f64) -> i32, ffi::SQLITE_ERROR);
forward!(last_error, xGetLastError, (length: i32, out: *mut c_char) -> i32, 0);
