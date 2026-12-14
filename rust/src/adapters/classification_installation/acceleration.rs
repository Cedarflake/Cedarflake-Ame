use std::path::Path;

use crate::domain::ScanError;
use crate::domain::classification_acceleration::DevicePreference;
use crate::ports::classification_acceleration::ClassificationAccelerationRepository;

use super::{ClassificationInstallationStore, open, storage_error};

impl ClassificationAccelerationRepository for ClassificationInstallationStore {
    fn preference(&self, path: &Path) -> Result<DevicePreference, ScanError> {
        if !path.try_exists().map_err(storage_error)? {
            return Ok(DevicePreference::Automatic);
        }
        let (enabled, id) = open(path)?
            .query_row(
                "SELECT gpu_enabled, preferred_gpu_id FROM acceleration WHERE id = 1",
                [],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .map_err(storage_error)?;
        DevicePreference::from_selection(enabled, id)
    }

    fn set_preference(&self, path: &Path, preference: &DevicePreference) -> Result<(), ScanError> {
        open(path)?
            .execute(
                "UPDATE acceleration SET gpu_enabled = ?1, preferred_gpu_id = ?2 WHERE id = 1",
                rusqlite::params![*preference != DevicePreference::Cpu, preference.gpu_id()],
            )
            .map_err(storage_error)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn changing_acceleration_preserves_selection_and_pending_download() {
        let temporary = tempfile::tempdir().unwrap();
        let path = temporary.path().join("classification.sqlite3");
        let store = ClassificationInstallationStore;
        assert_eq!(
            store.preference(&path).unwrap(),
            DevicePreference::Automatic
        );
        assert!(!path.exists());
        let connection = open(&path).unwrap();
        connection
            .execute_batch(
                "INSERT INTO installation VALUES (1, 'retained-models', 'retained-runtime');
                 INSERT INTO download_intent VALUES (1, 4, 'retained-package', 1);",
            )
            .unwrap();
        assert_eq!(
            store.preference(&path).unwrap(),
            DevicePreference::Automatic
        );
        for preference in [
            DevicePreference::Gpu("a".repeat(64)),
            DevicePreference::Automatic,
            DevicePreference::Cpu,
        ] {
            store.set_preference(&path, &preference).unwrap();
            assert_eq!(store.preference(&path).unwrap(), preference);
        }
        assert_eq!(
            connection
                .query_row("SELECT models FROM installation", [], |row| row
                    .get::<_, String>(0))
                .unwrap(),
            "retained-models"
        );
        assert_eq!(
            connection
                .query_row(
                    "SELECT generation FROM download_intent WHERE pending = 1",
                    [],
                    |row| row.get::<_, i64>(0)
                )
                .unwrap(),
            4
        );
    }

    #[test]
    fn schema_three_preserves_the_previous_switch_and_accepts_explicit_cards() {
        let root = tempfile::tempdir().unwrap();
        for (enabled, expected) in [(0, DevicePreference::Cpu), (1, DevicePreference::Automatic)] {
            let path = root.path().join(format!("settings-{enabled}.sqlite3"));
            let old = rusqlite::Connection::open(&path).unwrap();
            old.execute_batch("CREATE TABLE acceleration(id INTEGER PRIMARY KEY, gpu_enabled INTEGER NOT NULL) STRICT;
                               PRAGMA user_version = 3;").unwrap();
            old.execute("INSERT INTO acceleration VALUES(1, ?1)", [enabled])
                .unwrap();
            drop(old);
            let store = ClassificationInstallationStore;
            assert_eq!(store.preference(&path).unwrap(), expected);
            let manual = DevicePreference::Gpu("b".repeat(64));
            store.set_preference(&path, &manual).unwrap();
            assert_eq!(store.preference(&path).unwrap(), manual);
        }
    }
}
