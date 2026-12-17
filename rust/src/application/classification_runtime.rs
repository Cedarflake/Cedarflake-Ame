use std::path::PathBuf;
use std::sync::Arc;

use crate::adapters::SqliteCatalog;
use crate::domain::classification::ClassificationRecordId;
use crate::domain::classification::maintenance::CategoryMaintenancePlan;
use crate::domain::{LibraryChangeLane, ScanError};
use crate::ports::analysis_settings::LibraryAnalysisSettings;
use crate::ports::classification_encoder::ClassificationEncoderFactory;
use crate::ports::classification_setup::ClassificationSetupRepository;
use crate::ports::classification_work::ClassificationWorkRepository;

use super::classification_dispatch::{
    ClassificationDispatchSignals, ClassificationDispatchStep, ClassificationDispatcher,
};

mod control;
mod device;
mod discovery;
mod executor;
mod indexing;
mod interactive;
mod maintenance;
mod model_transition;
mod ownership;
mod production;
mod scheduling;
mod semantic;
mod setup;
pub use control::ClassificationRuntimeControl;
pub(crate) use discovery::policy::bundled_naming;
use executor::NativeExecutor;
pub use maintenance::{PreparedCategoryMaintenance, commit_category_maintenance};
pub(crate) use production::{available_gpus, semantic_index, vocabulary};

pub(crate) fn while_retired<T>(
    change: impl FnOnce() -> Result<T, ScanError>,
) -> Result<T, ScanError> {
    let _ownership = ownership::acquire()?;
    change()
}

pub(crate) fn recover_semantic_index(directory: &std::path::Path) -> Result<(), ScanError> {
    use crate::ports::semantic_features::SemanticIndexMaintenance;
    while_retired(|| semantic_index().recover(directory))
}

pub struct ClassificationRuntimePaths {
    pub database: PathBuf,
    pub feature_cache_directory: PathBuf,
    pub worker: PathBuf,
    pub models: PathBuf,
    pub runtime: PathBuf,
    pub preference: crate::domain::classification_acceleration::DevicePreference,
}

pub struct NativeClassificationRuntime {
    paths: ClassificationRuntimePaths,
    gpu_id: Option<String>,
    dispatcher: ClassificationDispatcher<SqliteCatalog, NativeExecutor>,
    control: ClassificationRuntimeControl,
    ownership: ownership::RuntimeOwnership<'static>,
}

impl NativeClassificationRuntime {
    pub fn open(
        paths: ClassificationRuntimePaths,
        session: ClassificationRecordId,
        signals: ClassificationDispatchSignals,
    ) -> Result<Self, ScanError> {
        let ownership = ownership::acquire()?;
        let mut catalog =
            super::catalog_session::open_catalog(&paths.database, LibraryChangeLane::Recovery)?;
        let preferences = catalog.analysis_preferences()?;
        let state = catalog.classification_dispatch_state()?;
        let run_id = state.run_id.as_ref().ok_or_else(setup::mismatch)?;
        let mut setup = catalog.load_classification_setup(run_id)?.ok_or_else(|| {
            ScanError::new(
                "classification_setup_missing",
                "The saved analysis settings are incomplete; choose an analysis configuration",
            )
        })?;
        let device = Arc::new(device::ClassificationDeviceState::default());
        let (factory, gpu_id) = production::encoder_factory(&paths, device.clone());
        if factory.recognizes_model(setup.run().model()) {
            setup = model_transition::replace_model(
                &mut catalog,
                setup,
                factory.compatibility(),
                &session,
            )?;
            if preferences.smart {
                setup = super::classification_configuration::default_refresh::refresh(
                    &mut catalog,
                    setup,
                    &session,
                )?;
            }
        }
        let control = ClassificationRuntimeControl::new(
            paths.database.clone(),
            session.clone(),
            signals.clone(),
            device,
        );
        let scheduler = production::analysis_scheduler(factory, signals.clone());
        let executor = NativeExecutor::new(
            &paths,
            setup,
            scheduler.client(super::analysis_scheduling::Priority::Background),
            preferences,
        );
        let dispatcher = ClassificationDispatcher::open(catalog, executor, session, signals)?;
        Ok(Self {
            paths,
            gpu_id,
            dispatcher,
            control,
            ownership,
        })
    }

    pub fn control(&self) -> ClassificationRuntimeControl {
        self.control.clone()
    }
    pub fn run(&mut self) -> Result<(), ScanError> {
        self.with_device_recovery(|runtime| runtime.dispatcher.run())
    }
    pub fn run_until_maintenance(&mut self) -> Result<Option<CategoryMaintenancePlan>, ScanError> {
        self.with_device_recovery(scheduling::run)
    }
    pub fn step(&mut self) -> Result<ClassificationDispatchStep, ScanError> {
        self.with_device_recovery(|runtime| runtime.dispatcher.step())
    }
}

impl Drop for NativeClassificationRuntime {
    fn drop(&mut self) {
        self.control.search.close();
        self.ownership.require_retirement();
        let _ = self.control.signals().close();
        if self.dispatcher.resources().1.scheduler().retire().is_ok() {
            self.ownership.confirm_retirement();
        }
    }
}

#[cfg(test)]
mod tests;
