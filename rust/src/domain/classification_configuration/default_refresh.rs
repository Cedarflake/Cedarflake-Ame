use crate::domain::ScanError;
use crate::domain::classification::default_purposes;
use crate::domain::classification::work::ClassificationDispatchMode;
use crate::domain::classification::{ClassificationAnalysisSetup, ClassificationRecordId};

use super::{
    ClassificationConfigurationAction, ClassificationConfigurationChange,
    ClassificationConfigurationSnapshot,
};

pub struct ClassificationDefaultsRefresh {
    previous_run: ClassificationRecordId,
    configuration: ClassificationConfigurationChange,
}

impl ClassificationDefaultsRefresh {
    pub fn new(
        before: &ClassificationConfigurationSnapshot,
        previous: &ClassificationAnalysisSetup,
        replacement: ClassificationAnalysisSetup,
    ) -> Result<Self, ScanError> {
        if before.catalog.active_run_id.as_deref() != Some(previous.run().id().as_str())
            || before.dispatch.run_id.as_ref() != Some(previous.run().id())
            || before.catalog.configuration != Some(previous.run().configuration())
            || before.catalog.taxonomy.as_ref() != Some(previous.primary())
            || !matches!(
                before.dispatch.mode,
                ClassificationDispatchMode::Automatic | ClassificationDispatchMode::Paused
            )
            || previous.run().model() != replacement.run().model()
            || previous.run().id() == replacement.run().id()
            || previous.primary().revision() == replacement.primary().revision()
            || previous.primary().categories().len() != replacement.primary().categories().len()
        {
            return Err(changed());
        }
        let refinements = default_purposes::refinements();
        for (old, new) in previous
            .primary()
            .categories()
            .iter()
            .zip(replacement.primary().categories())
        {
            if old != new
                && !refinements
                    .iter()
                    .any(|refinement| refinement.admits(old, new))
            {
                return Err(changed());
            }
        }
        Ok(Self {
            previous_run: previous.run().id().clone(),
            configuration: ClassificationConfigurationChange {
                operation_id: replacement.run().id().clone(),
                expected_catalog_revision: before.catalog.revision,
                expected_dispatch_revision: before.dispatch.revision,
                setup: replacement,
                action: ClassificationConfigurationAction::Save,
            },
        })
    }

    pub fn previous_run(&self) -> &ClassificationRecordId {
        &self.previous_run
    }

    pub fn configuration(&self) -> &ClassificationConfigurationChange {
        &self.configuration
    }
}

fn changed() -> ScanError {
    ScanError::new(
        "classification_defaults_changed",
        "The saved defaults no longer match the admitted description refinement",
    )
}
