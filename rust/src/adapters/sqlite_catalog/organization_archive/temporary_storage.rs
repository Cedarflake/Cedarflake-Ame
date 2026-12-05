use std::ops::Deref;
use std::path::Path;
use std::rc::Rc;

use rusqlite::{Connection, OpenFlags};

use crate::domain::ScanError;
use crate::ports::catalog_capacity::CatalogCapacity;

use super::super::{PriorityTransaction, SqliteCatalog, SqliteCatalogSession};
use super::database_error;

mod allocation_unit;
mod budget;
mod file;
mod vfs;

#[derive(Clone)]
pub(super) struct TemporaryStorage {
    registration: Rc<vfs::Registration>,
}

impl TemporaryStorage {
    pub(super) fn new(
        directory: &Path,
        capacity: Rc<dyn CatalogCapacity>,
    ) -> Result<Self, ScanError> {
        Ok(Self {
            registration: vfs::Registration::new(directory, capacity)?,
        })
    }

    pub(super) fn capacity(&self) -> &dyn CatalogCapacity {
        self.registration.context.capacity.as_ref()
    }

    pub(super) fn reserve_headroom(&self, bytes: u64) {
        self.registration.context.budget.reserve_headroom(bytes);
    }

    pub(super) fn refresh_before_growth(&self) {
        self.registration.context.budget.invalidate();
    }

    pub(super) fn result<T>(&self, result: Result<T, ScanError>) -> Result<T, ScanError> {
        self.registration.context.budget.result(result)
    }

    pub(super) fn open(
        &self,
        path: &Path,
        flags: OpenFlags,
    ) -> Result<ArchiveConnection, ScanError> {
        self.refresh_before_growth();
        let connection = self.result(
            Connection::open_with_flags_and_vfs(path, flags, self.registration.name())
                .map_err(database_error),
        )?;
        self.result(
            connection
                .execute_batch("PRAGMA threads=0;")
                .map_err(database_error),
        )?;
        Ok(ArchiveConnection {
            connection,
            storage: self.clone(),
        })
    }

    pub(super) fn open_catalog(
        &self,
        session: &SqliteCatalogSession,
    ) -> Result<ArchiveCatalog, ScanError> {
        self.refresh_before_growth();
        // SAFETY: The wrapper retains this registration through close and exposes no movable or
        // mutable catalog reference; its Rc prevents transfer to another thread.
        let catalog =
            self.result(unsafe { session.open_with_archive_vfs(self.registration.name()) })?;
        Ok(ArchiveCatalog {
            catalog,
            _storage: self.clone(),
        })
    }
}

pub(super) struct ArchiveConnection {
    connection: Connection,
    storage: TemporaryStorage,
}

impl ArchiveConnection {
    pub(super) fn storage(&self) -> &TemporaryStorage {
        &self.storage
    }
}

impl Deref for ArchiveConnection {
    type Target = Connection;
    fn deref(&self) -> &Self::Target {
        &self.connection
    }
}

pub(super) struct ArchiveCatalog {
    catalog: SqliteCatalog,
    _storage: TemporaryStorage,
}

impl ArchiveCatalog {
    pub(super) fn connection(&self) -> &Connection {
        &self.catalog.connection
    }

    pub(super) fn begin_user_interactive_write(
        &mut self,
    ) -> Result<PriorityTransaction<'_>, ScanError> {
        self.catalog.begin_user_interactive_write()
    }
}

#[cfg(test)]
mod tests;
