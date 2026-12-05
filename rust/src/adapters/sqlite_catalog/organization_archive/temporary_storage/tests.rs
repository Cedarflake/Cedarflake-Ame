use std::cell::Cell;
use std::ffi::CString;
use std::fs;
use std::path::PathBuf;
use std::sync::{
    Arc,
    atomic::{AtomicBool, Ordering},
};

use rusqlite::ffi;

use super::*;

const MIB: u64 = 1024 * 1024;

struct Capacity {
    root: PathBuf,
    total: Cell<u64>,
    unavailable: Cell<bool>,
    peak_spill: Cell<u64>,
    spilled: Arc<AtomicBool>,
}

fn occupied(path: &Path) -> u64 {
    fs::read_dir(path)
        .unwrap()
        .map(|entry| {
            let entry = entry.unwrap();
            if entry.file_type().unwrap().is_dir() {
                occupied(&entry.path())
            } else {
                // Windows directory enumeration can retain stale lengths for open sorter files.
                let current = fs::File::open(entry.path())
                    .unwrap()
                    .metadata()
                    .unwrap()
                    .len();
                current.div_ceil(4096) * 4096
            }
        })
        .sum()
}

impl CatalogCapacity for Capacity {
    fn available_for(&self, _: &Path) -> Result<u64, ScanError> {
        if self.unavailable.get() {
            return Err(ScanError::new("probe_failed", "Capacity unavailable"));
        }
        let spill: u64 = fs::read_dir(&self.root)
            .unwrap()
            .filter_map(|entry| {
                let entry = entry.unwrap();
                entry
                    .file_type()
                    .unwrap()
                    .is_dir()
                    .then(|| occupied(&entry.path()))
            })
            .sum();
        self.peak_spill.set(self.peak_spill.get().max(spill));
        self.spilled.store(spill > 0, Ordering::Relaxed);
        Ok(self.total.get().saturating_sub(occupied(&self.root)))
    }
}

fn capacity(root: &Path, total: u64) -> Rc<Capacity> {
    Rc::new(Capacity {
        root: root.to_owned(),
        total: Cell::new(total),
        unavailable: Cell::new(false),
        peak_spill: Cell::new(0),
        spilled: Arc::default(),
    })
}

fn seed(root: &Path) -> PathBuf {
    let path = root.join("source.sqlite");
    let connection = Connection::open(&path).unwrap();
    connection
        .execute_batch(
            "CREATE TABLE source(id INTEGER PRIMARY KEY, payload TEXT NOT NULL);
         WITH RECURSIVE rows(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM rows WHERE n<4096)
         INSERT INTO source SELECT n, printf('%08d', 4096-n) || hex(zeroblob(2044)) FROM rows;",
        )
        .unwrap();
    path
}

fn sorted(connection: &Connection) -> Result<i64, ScanError> {
    connection
        .query_row(
            "SELECT SUM(length(payload)) FROM (SELECT payload FROM source ORDER BY payload)",
            [],
            |row| row.get(0),
        )
        .map_err(database_error)
}

fn open_sort(storage: &TemporaryStorage, path: &Path) -> ArchiveConnection {
    let connection = storage
        .open(path, OpenFlags::SQLITE_OPEN_READ_ONLY)
        .unwrap();
    connection
        .execute_batch("PRAGMA temp_store=FILE; PRAGMA cache_size=-32; PRAGMA temp.cache_size=-32;")
        .unwrap();
    connection
}

#[test]
fn archive_sort_spills_to_owned_disk_and_retires_its_registration() {
    let directory = tempfile::tempdir().unwrap();
    let path = seed(directory.path());
    let before = fs::read(&path).unwrap();
    let capacity = capacity(directory.path(), 128 * MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
    let owned = storage.registration.context.directory.path().to_owned();
    let name = CString::new(storage.registration.name()).unwrap();
    // SAFETY: This only observes SQLite's registry; no pointer is retained after the assertion.
    let default = unsafe { ffi::sqlite3_vfs_find(std::ptr::null()) };
    let connection = open_sort(&storage, &path);
    assert_eq!(storage.result(sorted(&connection)).unwrap(), 4096 * 4096);
    assert!(
        capacity.peak_spill.get() > MIB,
        "The query must write a real sorter file"
    );
    drop(storage);
    assert!(
        owned.exists(),
        "The connection retains the storage registration"
    );
    drop(connection);
    assert!(!owned.exists());
    assert_eq!(fs::read(path).unwrap(), before);
    // SAFETY: The owned connection has closed and the registration must have retired.
    unsafe {
        assert!(ffi::sqlite3_vfs_find(name.as_ptr()).is_null());
        assert_eq!(ffi::sqlite3_vfs_find(std::ptr::null()), default);
    }
}

#[test]
fn archive_sort_stops_before_exhaustion_and_same_database_succeeds_after_space_is_freed() {
    let directory = tempfile::tempdir().unwrap();
    let path = seed(directory.path());
    let source_bytes = occupied(directory.path());
    let before = fs::read(&path).unwrap();
    let capacity = capacity(directory.path(), source_bytes + 4 * MIB);
    {
        let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
        let connection = open_sort(&storage, &path);
        let failure = storage.result(sorted(&connection)).unwrap_err();
        assert_eq!(failure.code, "organization_archive_space_insufficient");
        assert!(capacity.peak_spill.get() > 0);
        assert!(
            capacity.peak_spill.get() <= 4 * MIB - MIB / 2,
            "Spill peak {} exceeds the admitted {} bytes",
            capacity.peak_spill.get(),
            4 * MIB - MIB / 2
        );
    }
    assert_eq!(occupied(directory.path()), source_bytes);
    assert_eq!(fs::read(&path).unwrap(), before);
    capacity.total.set(source_bytes + 64 * MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
    let connection = open_sort(&storage, &path);
    assert_eq!(storage.result(sorted(&connection)).unwrap(), 4096 * 4096);
}

#[test]
fn archive_temp_tables_share_capacity_and_probe_failure_remains_distinct() {
    let directory = tempfile::tempdir().unwrap();
    let path = directory.path().join("empty.sqlite");
    Connection::open(&path)
        .unwrap()
        .execute_batch("CREATE TABLE retained(value);")
        .unwrap();
    let capacity = capacity(directory.path(), occupied(directory.path()) + 3 * MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
    let connection = storage
        .open(&path, OpenFlags::SQLITE_OPEN_READ_ONLY)
        .unwrap();
    connection
        .execute_batch("PRAGMA temp_store=FILE; PRAGMA temp.cache_size=-32;")
        .unwrap();
    let fill = "WITH RECURSIVE rows(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM rows WHERE n<1500)
                SELECT zeroblob(1024) FROM rows";
    connection
        .execute_batch(&format!("CREATE TEMP TABLE first AS {fill};"))
        .unwrap();
    let failure = storage
        .result(
            connection
                .execute_batch(&format!("CREATE TEMP TABLE second AS {fill};"))
                .map_err(database_error),
        )
        .unwrap_err();
    assert_eq!(failure.code, "organization_archive_space_insufficient");
    drop(connection);
    drop(storage);
    assert!(
        fs::read_dir(directory.path()).unwrap().all(|entry| !entry
            .unwrap()
            .file_type()
            .unwrap()
            .is_dir())
    );
    capacity.unavailable.set(true);
    let storage = TemporaryStorage::new(directory.path(), capacity).unwrap();
    let connection = storage
        .open(&path, OpenFlags::SQLITE_OPEN_READ_ONLY)
        .unwrap();
    let failure = storage.result(connection.execute_batch(&format!(
        "PRAGMA temp_store=FILE; PRAGMA temp.cache_size=-32; CREATE TEMP TABLE failed AS {fill};"
    )).map_err(database_error)).unwrap_err();
    assert_eq!(failure.code, "organization_archive_space_unavailable");
}

#[test]
fn archive_interrupted_disk_sort_cleans_up_and_preserves_input() {
    let directory = tempfile::tempdir().unwrap();
    let path = seed(directory.path());
    let before = fs::read(&path).unwrap();
    let capacity = capacity(directory.path(), 128 * MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
    let connection = open_sort(&storage, &path);
    let spilled = Arc::clone(&capacity.spilled);
    connection
        .progress_handler(100, Some(move || spilled.load(Ordering::Relaxed)))
        .unwrap();
    let result = connection
        .query_row("SELECT payload FROM source ORDER BY payload", [], |row| {
            row.get::<_, String>(0)
        })
        .unwrap_err();
    assert_eq!(
        result.sqlite_error_code(),
        Some(rusqlite::ErrorCode::OperationInterrupted)
    );
    assert!(capacity.peak_spill.get() > 0);
    drop(connection);
    drop(storage);
    assert_eq!(fs::read(path).unwrap(), before);
    assert!(
        fs::read_dir(directory.path()).unwrap().all(|entry| !entry
            .unwrap()
            .file_type()
            .unwrap()
            .is_dir())
    );
}

#[test]
fn archive_native_disk_full_remains_actionable_after_a_successful_capacity_probe() {
    let directory = tempfile::tempdir().unwrap();
    let capacity = capacity(directory.path(), 128 * MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity).unwrap();
    for growth in [0, 4096] {
        assert_eq!(
            storage
                .registration
                .context
                .budget
                .with_growth(growth, || ffi::SQLITE_FULL),
            ffi::SQLITE_FULL
        );
        let failure = storage
            .result::<()>(Err(ScanError::new("database", "Native disk full")))
            .unwrap_err();
        assert_eq!(failure.code, "organization_archive_space_insufficient");
    }
}

#[test]
fn archive_preallocation_cannot_bypass_capacity_and_failure_allows_file_retirement() {
    let directory = tempfile::tempdir().unwrap();
    let path = directory.path().join("scratch.sqlite");
    let capacity = capacity(directory.path(), MIB);
    let storage = TemporaryStorage::new(directory.path(), capacity.clone()).unwrap();
    let connection = storage.open(&path, OpenFlags::default()).unwrap();
    // SAFETY: The file belongs to this live, idle connection. No SQL or other thread accesses it
    // during these native calls, and no handle is retained after the connection is dropped.
    unsafe {
        let mut file: *mut ffi::sqlite3_file = std::ptr::null_mut();
        assert_eq!(
            ffi::sqlite3_file_control(
                connection.handle(),
                c"main".as_ptr(),
                ffi::SQLITE_FCNTL_FILE_POINTER,
                (&raw mut file).cast(),
            ),
            ffi::SQLITE_OK
        );
        assert!(!file.is_null());
        let methods = &*(*file).pMethods;
        let mut chunk = (16 * MIB) as i32;
        let mut hint = (16 * MIB) as i64;
        assert_eq!(
            methods.xFileControl.unwrap()(
                file,
                ffi::SQLITE_FCNTL_CHUNK_SIZE,
                (&raw mut chunk).cast()
            ),
            ffi::SQLITE_OK
        );
        assert_eq!(
            methods.xFileControl.unwrap()(
                file,
                ffi::SQLITE_FCNTL_SIZE_HINT,
                (&raw mut hint).cast()
            ),
            ffi::SQLITE_OK
        );
        let mut length = 0;
        assert_eq!(
            methods.xFileSize.unwrap()(file, &raw mut length),
            ffi::SQLITE_OK
        );
        assert_eq!(
            length, 0,
            "Advisory preallocation must not allocate storage"
        );
        assert_eq!(
            methods.xTruncate.unwrap()(file, (MIB / 2) as i64),
            ffi::SQLITE_OK
        );
        assert_eq!(
            methods.xFileSize.unwrap()(file, &raw mut length),
            ffi::SQLITE_OK
        );
        assert_eq!(
            length,
            (MIB / 2) as i64,
            "Native chunk rounding stays disabled"
        );
        capacity.total.set(0);
        storage.refresh_before_growth();
        assert_eq!(
            methods.xTruncate.unwrap()(file, MIB as i64),
            ffi::SQLITE_FULL
        );
        assert_eq!(
            methods.xFileSize.unwrap()(file, &raw mut length),
            ffi::SQLITE_OK
        );
        assert_eq!(length, (MIB / 2) as i64);
        let overwrite = [0_u8; 4096];
        assert_eq!(
            methods.xWrite.unwrap()(file, overwrite.as_ptr().cast(), 4096, 0),
            ffi::SQLITE_OK
        );
        assert_eq!(methods.xTruncate.unwrap()(file, 0), ffi::SQLITE_OK);
    }
    drop(connection);
    drop(storage);
    assert_eq!(fs::metadata(path).unwrap().len(), 0);
}
