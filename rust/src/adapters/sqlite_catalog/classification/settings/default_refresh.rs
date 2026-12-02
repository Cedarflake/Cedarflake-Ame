use crate::domain::ScanError;
use crate::domain::classification_configuration::{
    ClassificationConfigurationSnapshot, ClassificationDefaultsRefresh,
};
use crate::ports::classification_configuration::ClassificationDefaultsRepository;

use super::{SqliteCatalog, database_error, load_catalog_revision, operations};

impl ClassificationDefaultsRepository for SqliteCatalog {
    fn refresh_classification_defaults(
        &mut self,
        change: &ClassificationDefaultsRefresh,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError> {
        let transaction = self.begin_user_interactive_write()?;
        let previous_revision = load_catalog_revision(&transaction)?;
        let configuration = change.configuration();
        let digest = super::request_digest(configuration)?;
        if operations::replay(&transaction, &configuration.operation_id, &digest)?.is_none() {
            let before = super::load(&transaction)?;
            if before.catalog.active_run_id.as_deref() != Some(change.previous_run().as_str()) {
                return Err(super::changed());
            }
            let display = super::super::display::RetainedDisplay::capture(
                &transaction,
                configuration.setup.run(),
            )?;
            super::apply(&transaction, configuration, &digest)?;
            if let Some(display) = display {
                display.retain(&transaction)?;
            }
        }
        let snapshot = super::load(&transaction)?;
        let revision = load_catalog_revision(&transaction)?;
        transaction.commit().map_err(database_error)?;
        self.session
            .gallery_projections
            .classification_committed(previous_revision, revision);
        Ok(snapshot)
    }
}
