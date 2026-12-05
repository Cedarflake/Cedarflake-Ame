use std::cell::RefCell;
use std::collections::VecDeque;

use super::*;

struct SimulatedCapacity {
    available: RefCell<VecDeque<Result<u64, ScanError>>>,
    fallback: u64,
}

impl CatalogCapacity for SimulatedCapacity {
    fn available_for(&self, _: &Path) -> Result<u64, ScanError> {
        self.available
            .borrow_mut()
            .pop_front()
            .unwrap_or(Ok(self.fallback))
    }
}

fn policy(page_size: u64) -> BudgetPolicy {
    BudgetPolicy {
        growth_window_bytes: page_size * 8,
        refresh_growth_bytes: page_size,
        max_headroom_bytes: 0,
        headroom_divisor: 8,
    }
}

#[test]
fn staging_budget_advances_a_real_database_beyond_its_initial_growth_window() {
    let file = tempfile::NamedTempFile::new().unwrap();
    let connection = Connection::open(file.path()).unwrap();
    let page_size = pragma_value(&connection, "page_size").unwrap();
    let capacity = SimulatedCapacity {
        available: RefCell::new(VecDeque::new()),
        fallback: page_size * 64,
    };
    let mut budget =
        StorageBudget::start(&connection, file.path(), &capacity, policy(page_size)).unwrap();
    let initial_limit = pragma_value(&connection, "max_page_count").unwrap();
    connection
        .execute("CREATE TABLE staged(value BLOB)", [])
        .unwrap();
    connection
        .execute(
            "INSERT INTO staged VALUES (zeroblob(?1))",
            [page_size as i64 * 2],
        )
        .unwrap();
    budget.before_record(&connection, &capacity).unwrap();
    assert!(pragma_value(&connection, "max_page_count").unwrap() > initial_limit);
    connection
        .execute(
            "INSERT INTO staged VALUES (zeroblob(?1))",
            [page_size as i64 * 6],
        )
        .unwrap();
    assert!(pragma_value(&connection, "page_count").unwrap() > initial_limit);
}

#[test]
fn staging_budget_distinguishes_capacity_failure_from_low_space() {
    let file = tempfile::NamedTempFile::new().unwrap();
    let connection = Connection::open(file.path()).unwrap();
    let page_size = pragma_value(&connection, "page_size").unwrap();
    let unavailable = SimulatedCapacity {
        available: RefCell::new(VecDeque::from([Err(ScanError::new(
            "capacity_failed",
            "simulated probe failure",
        ))])),
        fallback: page_size * 64,
    };
    assert_eq!(
        StorageBudget::start(&connection, file.path(), &unavailable, policy(page_size))
            .err()
            .unwrap()
            .code,
        "organization_archive_space_unavailable"
    );
    let low = SimulatedCapacity {
        available: RefCell::new(VecDeque::from([Ok(0)])),
        fallback: page_size,
    };
    assert_eq!(
        StorageBudget::start(&connection, file.path(), &low, policy(page_size))
            .err()
            .unwrap()
            .code,
        "organization_archive_space_insufficient"
    );
}

struct VolumeCapacity(u64);

impl CatalogCapacity for VolumeCapacity {
    fn available_for(&self, path: &Path) -> Result<u64, ScanError> {
        Ok(self
            .0
            .saturating_sub(std::fs::metadata(path).unwrap().len()))
    }
}

fn staging_connection(file: &tempfile::NamedTempFile) -> Connection {
    let connection = Connection::open(file.path()).unwrap();
    connection
        .execute_batch(
            "PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF;
         PRAGMA temp_store=FILE; PRAGMA cache_size=-2048; PRAGMA foreign_keys=OFF;",
        )
        .unwrap();
    connection
}

fn create_schema(connection: &Connection) {
    connection.execute_batch(super::super::schema::SQL).unwrap();
    connection
        .execute_batch(super::super::classification_schema::SQL)
        .unwrap();
    connection
        .execute(
            "INSERT INTO archive_root_evidence VALUES ('root', 'C:\\Photos', NULL, NULL)",
            [],
        )
        .unwrap();
}

fn insert_version(connection: &Connection, index: usize, payload: &str) -> Result<(), ScanError> {
    connection
        .execute(
            "INSERT INTO archive_version_evidence
         VALUES (?1, ?2, 'root', 1, 0, NULL, NULL, ?3, NULL, NULL, 1)",
            rusqlite::params![
                format!("location-{index}"),
                format!("asset-{index}"),
                payload
            ],
        )
        .map_err(database_error)?;
    Ok(())
}

#[test]
fn staging_budget_refreshes_a_small_window_before_larger_free_space_can_be_used() {
    let file = tempfile::NamedTempFile::new().unwrap();
    let connection = staging_connection(&file);
    let capacity = SimulatedCapacity {
        available: RefCell::new(VecDeque::from([Ok(2 * 1024 * 1024)])),
        fallback: 64 * 1024 * 1024,
    };
    let mut budget =
        StorageBudget::start(&connection, file.path(), &capacity, DEFAULT_POLICY).unwrap();
    let initial_pages = pragma_value(&connection, "max_page_count").unwrap();
    create_schema(&connection);
    let transaction = connection.unchecked_transaction().unwrap();
    let payload = "x".repeat(32 * 1024);
    for index in 0..100 {
        budget.before_record(&transaction, &capacity).unwrap();
        insert_version(&transaction, index, &payload).unwrap();
    }
    budget.before_validation(&transaction, &capacity).unwrap();
    transaction.commit().unwrap();
    assert_eq!(
        connection
            .query_row("SELECT COUNT(*) FROM archive_version_evidence", [], |row| {
                row.get::<_, i64>(0)
            })
            .unwrap(),
        100
    );
    assert!(pragma_value(&connection, "page_count").unwrap() > initial_pages);
}

#[test]
fn staging_budget_accounts_for_buffered_pages_before_growth_and_commit() {
    let available_bytes = 8 * 1024 * 1024;
    let staging_limit_bytes = 7 * 1024 * 1024;
    for (records, should_fit) in [(15, true), (20, false)] {
        let file = tempfile::NamedTempFile::new().unwrap();
        let connection = staging_connection(&file);
        let capacity = VolumeCapacity(available_bytes);
        let mut budget =
            StorageBudget::start(&connection, file.path(), &capacity, DEFAULT_POLICY).unwrap();
        create_schema(&connection);
        let transaction = connection.unchecked_transaction().unwrap();
        let payload = "x".repeat(400 * 1024);
        let page_bytes = pragma_value(&transaction, "page_size").unwrap();
        let mut pending_seen = false;
        let result = (|| {
            for index in 0..records {
                budget.before_record(&transaction, &capacity)?;
                assert!(
                    pragma_value(&transaction, "max_page_count").unwrap() * page_bytes
                        <= staging_limit_bytes,
                    "Cached writes and repeated refreshes must preserve the volume headroom"
                );
                insert_version(&transaction, index, &payload)?;
                pending_seen |= pragma_value(&transaction, "page_count").unwrap() * page_bytes
                    > std::fs::metadata(file.path()).unwrap().len();
            }
            budget.before_validation(&transaction, &capacity)?;
            assert!(
                pragma_value(&transaction, "max_page_count").unwrap() * page_bytes
                    <= staging_limit_bytes
            );
            Ok::<(), ScanError>(())
        })();
        assert!(
            pending_seen,
            "The fixture must exercise unflushed SQLite pages"
        );
        if should_fit {
            result.unwrap();
            transaction.commit().unwrap();
            assert_eq!(
                connection
                    .query_row("SELECT COUNT(*) FROM archive_version_evidence", [], |row| {
                        row.get::<_, i64>(0)
                    })
                    .unwrap(),
                records as i64
            );
        } else {
            assert_eq!(
                result.unwrap_err().code,
                "organization_archive_space_insufficient"
            );
            drop(transaction);
        }
        assert!(std::fs::metadata(file.path()).unwrap().len() <= staging_limit_bytes);
    }
}

#[test]
fn staging_budget_allows_validation_without_growth_at_the_admitted_page_ceiling() {
    let file = tempfile::NamedTempFile::new().unwrap();
    let connection = staging_connection(&file);
    let capacity = VolumeCapacity(2 * 1024 * 1024);
    let mut budget =
        StorageBudget::start(&connection, file.path(), &capacity, DEFAULT_POLICY).unwrap();
    create_schema(&connection);
    let transaction = connection.unchecked_transaction().unwrap();
    budget.before_record(&transaction, &capacity).unwrap();
    insert_version(&transaction, 0, &"x".repeat(32 * 1024)).unwrap();
    let page_count = pragma_value(&transaction, "page_count").unwrap();
    let committed_bytes = page_count * pragma_value(&transaction, "page_size").unwrap();
    let capacity = VolumeCapacity(committed_bytes + 256 * 1024);
    budget.before_validation(&transaction, &capacity).unwrap();
    assert_eq!(
        pragma_value(&transaction, "max_page_count").unwrap(),
        page_count
    );
    assert_eq!(
        transaction
            .query_row("SELECT COUNT(*) FROM archive_version_evidence", [], |row| {
                row.get::<_, i64>(0)
            })
            .unwrap(),
        1
    );
    transaction.commit().unwrap();
    assert_eq!(
        std::fs::metadata(file.path()).unwrap().len(),
        committed_bytes
    );
}

#[test]
fn staging_budget_admits_bulk_validation_growth_within_actual_capacity() {
    let file = tempfile::NamedTempFile::new().unwrap();
    let connection = staging_connection(&file);
    let page_size = pragma_value(&connection, "page_size").unwrap();
    let available_bytes = 2 * 1024 * 1024;
    let capacity = VolumeCapacity(available_bytes);
    let mut budget =
        StorageBudget::start(&connection, file.path(), &capacity, policy(page_size)).unwrap();
    connection
        .execute("CREATE TABLE staged(value BLOB)", [])
        .unwrap();
    let transaction = connection.unchecked_transaction().unwrap();
    for _ in 0..20 {
        budget.before_record(&transaction, &capacity).unwrap();
        transaction
            .execute("INSERT INTO staged VALUES (zeroblob(4096))", [])
            .unwrap();
    }
    let streaming_limit = pragma_value(&transaction, "max_page_count").unwrap();
    budget.before_validation(&transaction, &capacity).unwrap();
    transaction
        .execute("UPDATE staged SET value=zeroblob(16384)", [])
        .unwrap();
    assert!(pragma_value(&transaction, "page_count").unwrap() > streaming_limit);
    transaction.commit().unwrap();
    assert_eq!(
        connection
            .query_row("SELECT SUM(length(value)) FROM staged", [], |row| row
                .get::<_, i64>(0))
            .unwrap(),
        20 * 16384
    );
    assert!(std::fs::metadata(file.path()).unwrap().len() <= available_bytes);
}
