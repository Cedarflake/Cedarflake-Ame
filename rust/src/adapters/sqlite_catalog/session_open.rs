use std::sync::Arc;

use rusqlite::{Connection, OpenFlags};

use crate::domain::{LibraryChangeLane, ScanError};

use super::{
    LOCATION_STAGE_BATCH, SqliteCatalog, SqliteCatalogReadStage, SqliteCatalogSession,
    configure_catalog_connection, database_error, open_catalog_database_identity_guard,
    stale_catalog_session_error,
};

impl SqliteCatalogSession {
    pub(super) fn open_in_lane_with_read_stage(
        &self,
        _lane: LibraryChangeLane,
        before_stage: impl FnMut(SqliteCatalogReadStage) -> Result<(), ScanError>,
    ) -> Result<SqliteCatalog, ScanError> {
        self.open_admitted(before_stage, None)
    }

    /// # Safety
    /// The caller must retain the named archive VFS and keep this connection on its owning thread
    /// until close. The returned catalog must enter its operation-owned wrapper before other use.
    pub(super) unsafe fn open_with_archive_vfs(
        &self,
        vfs: &str,
    ) -> Result<SqliteCatalog, ScanError> {
        self.open_admitted(|_| Ok(()), Some(vfs))
    }

    fn open_admitted(
        &self,
        mut before_stage: impl FnMut(SqliteCatalogReadStage) -> Result<(), ScanError>,
        vfs: Option<&str>,
    ) -> Result<SqliteCatalog, ScanError> {
        let identity_guard = open_catalog_database_identity_guard(&self.path)?;
        let before_identity = &identity_guard.identity;
        if before_identity != &self.database_identity {
            return Err(stale_catalog_session_error());
        }
        before_stage(SqliteCatalogReadStage::Open)?;
        let connection = match vfs {
            Some(vfs) => {
                let connection =
                    Connection::open_with_flags_and_vfs(&self.path, OpenFlags::default(), vfs)
                        .map_err(database_error)?;
                connection
                    .execute_batch("PRAGMA threads=0;")
                    .map_err(database_error)?;
                connection
            }
            None => Connection::open(&self.path).map_err(database_error)?,
        };
        configure_catalog_connection(&connection)?;
        before_stage(SqliteCatalogReadStage::Validation)?;
        self.validate_connection_proof(&connection, before_identity, &identity_guard)?;
        Ok(SqliteCatalog {
            path: self.path.clone(),
            connection,
            identity_guard,
            session: self.clone(),
            write_admission: Arc::clone(&self.write_admission),
            pending_locations: Vec::with_capacity(LOCATION_STAGE_BATCH),
            pending_authoritative_retry_paths: Vec::new(),
            metadata_recheck_admission: Default::default(),
        })
    }
}
