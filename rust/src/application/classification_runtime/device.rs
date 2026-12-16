use std::sync::Mutex;

use crate::domain::ScanError;
use crate::domain::classification::ClassificationRecordId;
use crate::domain::classification_acceleration::{ClassificationDeviceStatus, GPU_UNAVAILABLE};
use crate::ports::classification_acceleration::ClassificationDeviceObserver;
use crate::ports::classification_encoder::ClassificationEncoderFactory;
use crate::ports::classification_work::ClassificationWorkRepository;

use super::super::analysis_scheduling::Priority;
use super::{NativeClassificationRuntime, NativeExecutor, model_transition, production, setup};

pub(super) fn gpu_failed(error: &ScanError) -> bool {
    error.code == GPU_UNAVAILABLE
}

// Keep failed devices out of subsequent maintenance sessions, without changing saved preferences.
static FAILED_GPUS: Mutex<Vec<String>> = Mutex::new(Vec::new());

pub(super) fn failed_gpus() -> Vec<String> {
    FAILED_GPUS
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
        .clone()
}

fn exclude_gpu(id: String) {
    let mut failed = FAILED_GPUS
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner());
    if failed.len() < 32 && !failed.contains(&id) {
        failed.push(id);
    }
}

impl NativeClassificationRuntime {
    pub(super) fn with_device_recovery<T>(
        &mut self,
        mut run: impl FnMut(&mut Self) -> Result<T, ScanError>,
    ) -> Result<T, ScanError> {
        loop {
            match run(self) {
                Err(error) if gpu_failed(&error) && !self.control.signals().is_closed()? => {
                    let Some(id) = self.gpu_id.take() else {
                        return Err(error);
                    };
                    exclude_gpu(id);
                    self.replace_failed_device()?;
                }
                outcome => return outcome,
            }
        }
    }

    fn replace_failed_device(&mut self) -> Result<(), ScanError> {
        let signals = self.control.signals();
        let session = &self.control.session;
        let (catalog, executor) = self.dispatcher.resources();
        executor.scheduler().retire()?;
        let state = catalog.classification_dispatch_state()?;
        if state.session_id.as_ref() != Some(session)
            || state.run_id.as_ref() != Some(executor.setup.run().id())
        {
            return Err(setup::mismatch());
        }
        let (factory, gpu_id) =
            production::encoder_factory(&self.paths, self.control.device.clone());
        // A session can have already switched from CPU to GPU at startup.
        let fallback = ClassificationRecordId::new(format!("fallback-{}", session.as_str()))
            .map_err(|_| setup::mismatch())?;
        let setup = model_transition::replace_model(
            catalog,
            executor.setup.clone(),
            factory.compatibility(),
            &fallback,
        )?;
        let state = catalog.classification_dispatch_state()?;
        if state.run_id.as_ref() != Some(setup.run().id())
            || state.session_id.as_ref().is_some_and(|id| id != session)
        {
            return Err(setup::mismatch());
        }
        catalog.open_classification_session(state.revision, session)?;
        let scheduler = production::analysis_scheduler(factory, signals.clone());
        *executor = NativeExecutor::new(
            &self.paths,
            setup,
            scheduler.client(Priority::Background),
            executor.preferences,
        );
        self.gpu_id = gpu_id;
        self.control.search.resume_after_device_change()?;
        signals.dispatch_changed()
    }
}

#[derive(Default)]
pub(super) struct ClassificationDeviceState(Mutex<Option<ClassificationDeviceStatus>>);

impl ClassificationDeviceState {
    pub(super) fn snapshot(&self) -> Result<Option<ClassificationDeviceStatus>, ScanError> {
        self.0.lock().map(|status| status.clone()).map_err(|_| {
            ScanError::new(
                "classification_device_state_unavailable",
                "The analysis device status is unavailable",
            )
        })
    }
}

impl ClassificationDeviceObserver for ClassificationDeviceState {
    fn device_changed(&self, status: ClassificationDeviceStatus) {
        // The callback stores a value only; a poisoned observer cannot authorize model work.
        if let Ok(mut current) = self.0.lock() {
            *current = Some(status);
        }
    }
}
