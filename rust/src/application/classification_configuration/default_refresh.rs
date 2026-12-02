use crate::domain::ScanError;
use crate::domain::classification::default_purposes;
use crate::domain::classification::work::ClassificationDispatchMode;
use crate::domain::classification::{ClassificationAnalysisSetup, ClassificationRecordId};
use crate::domain::classification_configuration::ClassificationDefaultsRefresh;
use crate::ports::classification_configuration::{
    ClassificationConfigurationRepository, ClassificationDefaultsRepository,
};
use crate::ports::classification_setup::ClassificationSetupRepository;

use super::super::classification_candidate;

pub(crate) fn refresh<R>(
    repository: &mut R,
    previous: ClassificationAnalysisSetup,
    session: &ClassificationRecordId,
) -> Result<ClassificationAnalysisSetup, ScanError>
where
    R: ClassificationConfigurationRepository
        + ClassificationDefaultsRepository
        + ClassificationSetupRepository,
{
    let before = repository.load_classification_configuration()?;
    if !matches!(
        before.dispatch.mode,
        ClassificationDispatchMode::Automatic | ClassificationDispatchMode::Paused
    ) {
        return Ok(previous);
    }
    let defaults = classification_candidate::initial_categories().map_err(super::invalid)?;
    let Some(rules) =
        default_purposes::refine(previous.primary(), &defaults).map_err(super::invalid)?
    else {
        return Ok(previous);
    };
    let operation = ClassificationRecordId::new(format!("defaults-{}", session.as_str()))
        .map_err(super::invalid)?;
    let replacement = classification_candidate::prepare(operation, rules, previous.run().model())
        .map_err(super::invalid)?;
    let change = ClassificationDefaultsRefresh::new(&before, &previous, replacement)?;
    let saved = repository.refresh_classification_defaults(&change)?;
    let run_id = saved.dispatch.run_id.as_ref().ok_or_else(missing)?;
    repository
        .load_classification_setup(run_id)?
        .ok_or_else(missing)
}

fn missing() -> ScanError {
    ScanError::new(
        "classification_defaults_changed",
        "The refreshed analysis setup is unavailable",
    )
}
