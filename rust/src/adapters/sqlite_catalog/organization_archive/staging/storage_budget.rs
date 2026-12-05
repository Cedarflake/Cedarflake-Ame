use std::path::{Path, PathBuf};

use rusqlite::Connection;

#[cfg(windows)]
use crate::adapters::LocalCatalogCapacity;
use crate::domain::ScanError;
use crate::ports::catalog_capacity::CatalogCapacity;

use super::super::{error, io_error};
use super::database_error;

const GROWTH_WINDOW_BYTES: u64 = 32 * 1024 * 1024;
const REFRESH_GROWTH_BYTES: u64 = 4 * 1024 * 1024;
const MAX_HEADROOM_BYTES: u64 = 64 * 1024 * 1024;
const HEADROOM_DIVISOR: u64 = 8;
const MAX_SQLITE_PAGES: u64 = u32::MAX as u64 - 1;

pub(super) const DEFAULT_POLICY: BudgetPolicy = BudgetPolicy {
    growth_window_bytes: GROWTH_WINDOW_BYTES,
    refresh_growth_bytes: REFRESH_GROWTH_BYTES,
    max_headroom_bytes: MAX_HEADROOM_BYTES,
    headroom_divisor: HEADROOM_DIVISOR,
};

#[derive(Clone, Copy)]
pub(super) struct BudgetPolicy {
    pub(super) growth_window_bytes: u64,
    pub(super) refresh_growth_bytes: u64,
    pub(super) max_headroom_bytes: u64,
    pub(super) headroom_divisor: u64,
}

pub(super) struct StagingCapacity;

impl CatalogCapacity for StagingCapacity {
    fn available_for(&self, path: &Path) -> Result<u64, ScanError> {
        #[cfg(windows)]
        {
            LocalCatalogCapacity.available_for(path)
        }
        #[cfg(not(windows))]
        {
            let _ = path;
            Ok(u64::MAX)
        }
    }
}

pub(super) struct StorageBudget {
    staging_path: PathBuf,
    page_size: u64,
    last_capacity_page_count: u64,
    max_page_count: u64,
    headroom_bytes: u64,
    policy: BudgetPolicy,
}

impl StorageBudget {
    pub(super) fn headroom_bytes(&self) -> u64 {
        self.headroom_bytes
    }

    pub(super) fn start(
        connection: &Connection,
        staging_path: &Path,
        capacity: &(impl CatalogCapacity + ?Sized),
        policy: BudgetPolicy,
    ) -> Result<Self, ScanError> {
        let page_size = pragma_value(connection, "page_size")?;
        if page_size == 0
            || policy.growth_window_bytes < page_size
            || policy.refresh_growth_bytes == 0
            || policy.headroom_divisor == 0
        {
            return Err(limit_unavailable());
        }
        let mut budget = Self {
            staging_path: staging_path.to_owned(),
            page_size,
            last_capacity_page_count: 0,
            max_page_count: 0,
            headroom_bytes: 0,
            policy,
        };
        budget.refresh(connection, capacity, policy.growth_window_bytes / page_size)?;
        Ok(budget)
    }

    pub(super) fn before_record(
        &mut self,
        connection: &Connection,
        capacity: &(impl CatalogCapacity + ?Sized),
    ) -> Result<(), ScanError> {
        let page_count = pragma_value(connection, "page_count")?;
        let growth = page_count
            .saturating_sub(self.last_capacity_page_count)
            .saturating_mul(self.page_size);
        let remaining = self
            .max_page_count
            .saturating_sub(page_count)
            .saturating_mul(self.page_size);
        if growth >= self.policy.refresh_growth_bytes
            || remaining <= self.policy.refresh_growth_bytes
        {
            self.refresh_from_page_count(
                connection,
                capacity,
                page_count,
                self.policy.growth_window_bytes / self.page_size,
            )?;
        }
        Ok(())
    }

    pub(super) fn before_validation(
        &mut self,
        connection: &Connection,
        capacity: &(impl CatalogCapacity + ?Sized),
    ) -> Result<(), ScanError> {
        // Legacy conversion can grow many rows in one statement; retain the volume budget.
        self.refresh(connection, capacity, MAX_SQLITE_PAGES)
    }

    fn refresh(
        &mut self,
        connection: &Connection,
        capacity: &(impl CatalogCapacity + ?Sized),
        max_growth_pages: u64,
    ) -> Result<(), ScanError> {
        let page_count = pragma_value(connection, "page_count")?;
        self.refresh_from_page_count(connection, capacity, page_count, max_growth_pages)
    }

    fn refresh_from_page_count(
        &mut self,
        connection: &Connection,
        capacity: &(impl CatalogCapacity + ?Sized),
        page_count: u64,
        max_growth_pages: u64,
    ) -> Result<(), ScanError> {
        let available = capacity
            .available_for(&self.staging_path)
            .map_err(capacity_unavailable)?;
        let file_bytes = std::fs::metadata(&self.staging_path)
            .map_err(io_error)?
            .len();
        let pending_bytes = (page_count * self.page_size).saturating_sub(file_bytes);
        // Allocated pages still in SQLite's cache have not reduced filesystem free space yet.
        let remaining = available
            .checked_sub(pending_bytes)
            .ok_or_else(space_insufficient)?;
        // This operation must not consume its own headroom as the staging file grows.
        let headroom = (remaining / self.policy.headroom_divisor)
            .min(self.policy.max_headroom_bytes)
            .max(self.headroom_bytes);
        let available_growth_pages = remaining
            .checked_sub(headroom)
            .ok_or_else(space_insufficient)?
            / self.page_size;
        if available_growth_pages == 0 && page_count == 0 {
            return Err(space_insufficient());
        }
        let max_page_count = page_count
            .saturating_add(available_growth_pages.min(max_growth_pages))
            .min(MAX_SQLITE_PAGES);
        let applied: u32 = connection
            .query_row(
                &format!("PRAGMA max_page_count = {max_page_count}"),
                [],
                |row| row.get(0),
            )
            .map_err(database_error)?;
        if u64::from(applied) != max_page_count {
            return Err(limit_unavailable());
        }
        self.last_capacity_page_count = page_count;
        self.max_page_count = max_page_count;
        self.headroom_bytes = headroom;
        Ok(())
    }
}

fn pragma_value(connection: &Connection, name: &str) -> Result<u64, ScanError> {
    connection
        .prepare_cached(&format!("PRAGMA {name}"))
        .map_err(database_error)?
        .query_row([], |row| row.get::<_, u32>(0).map(u64::from))
        .map_err(database_error)
}

fn capacity_unavailable(cause: ScanError) -> ScanError {
    error(
        "space_unavailable",
        format!(
            "Could not inspect free space for organization archive staging: {}",
            cause.message
        ),
    )
}

fn space_insufficient() -> ScanError {
    error(
        "space_insufficient",
        "The temporary organization archive database does not have enough free space",
    )
}

fn limit_unavailable() -> ScanError {
    error(
        "staging_limit",
        "The organization archive staging limit could not be applied",
    )
}

#[cfg(test)]
mod tests;
