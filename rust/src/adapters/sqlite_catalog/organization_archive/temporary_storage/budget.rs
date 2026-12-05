use std::cell::RefCell;
use std::path::PathBuf;
use std::rc::Rc;

use rusqlite::ffi;

use crate::domain::ScanError;
use crate::ports::catalog_capacity::CatalogCapacity;

use super::super::error;

const GROWTH_ALLOWANCE: u64 = 4 * 1024 * 1024;
const MAX_HEADROOM: u64 = 64 * 1024 * 1024;

pub(super) struct Budget {
    path: PathBuf,
    capacity: Rc<dyn CatalogCapacity>,
    allocation_unit: u64,
    state: RefCell<State>,
}

#[derive(Default)]
struct State {
    remaining: u64,
    headroom: u64,
    failure: Option<ScanError>,
}

impl Budget {
    pub(super) fn new(
        path: PathBuf,
        capacity: Rc<dyn CatalogCapacity>,
        allocation_unit: u64,
    ) -> Self {
        Self {
            path,
            capacity,
            allocation_unit,
            state: RefCell::default(),
        }
    }

    pub(super) fn growth(&self, current: u64, requested: u64) -> u64 {
        requested
            .div_ceil(self.allocation_unit)
            .saturating_sub(current.div_ceil(self.allocation_unit))
            .saturating_mul(self.allocation_unit)
    }

    pub(super) fn reserve_headroom(&self, bytes: u64) {
        let mut state = self.state.borrow_mut();
        if bytes > state.headroom {
            state.headroom = bytes;
            state.remaining = 0;
        }
    }

    pub(super) fn with_growth(&self, bytes: u64, write: impl FnOnce() -> i32) -> i32 {
        if bytes > 0 {
            let admitted = self.admit_growth(bytes);
            if admitted != ffi::SQLITE_OK {
                return admitted;
            }
        }
        let result = write();
        if result != ffi::SQLITE_OK {
            let mut state = self.state.borrow_mut();
            state.remaining = 0;
            if result == ffi::SQLITE_FULL {
                state.failure.get_or_insert_with(insufficient_space);
            }
        }
        result
    }

    fn admit_growth(&self, bytes: u64) -> i32 {
        let Ok(mut state) = self.state.try_borrow_mut() else {
            return ffi::SQLITE_IOERR;
        };
        if state.failure.is_some() {
            return ffi::SQLITE_FULL;
        }
        if bytes > state.remaining {
            let available = match self.capacity.available_for(&self.path) {
                Ok(available) => available,
                Err(cause) => {
                    state.failure = Some(error("space_unavailable", cause.message));
                    return ffi::SQLITE_IOERR;
                }
            };
            state.headroom = state
                .headroom
                .max((available / 8).min(MAX_HEADROOM))
                .max(self.allocation_unit);
            let writable = available.saturating_sub(state.headroom);
            if bytes > writable {
                state.failure = Some(insufficient_space());
                return ffi::SQLITE_FULL;
            }
            state.remaining = writable.min(GROWTH_ALLOWANCE.max(bytes));
        }
        state.remaining -= bytes;
        ffi::SQLITE_OK
    }

    pub(super) fn invalidate(&self) {
        self.state.borrow_mut().remaining = 0;
    }

    pub(super) fn result<T>(&self, result: Result<T, ScanError>) -> Result<T, ScanError> {
        match result {
            Ok(value) => Ok(value),
            Err(cause) => Err(self.state.borrow_mut().failure.take().unwrap_or(cause)),
        }
    }
}

fn insufficient_space() -> ScanError {
    error(
        "space_insufficient",
        "Organization archive temporary storage does not have enough free space",
    )
}
