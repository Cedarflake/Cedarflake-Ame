use crate::domain::ScanError;
use crate::domain::classification_acceleration::{
    ClassificationAccelerationSettings, DevicePreference,
};
use crate::ports::classification_acceleration::ClassificationAccelerationRepository;

use super::classification_desktop::installation_path;
use super::classification_model_installation::production::{
    application_data, installation_for_execution, installation_repository,
};
use super::{classification_desktop, classification_runtime, storage_paths};

pub(crate) fn load() -> Result<ClassificationAccelerationSettings, ScanError> {
    let path = installation_path(&storage_paths()?);
    let preference = installation_repository().preference(&path)?;
    let data = application_data()?;
    let runtime = installation_for_execution(&path, &data)?
        .map(|selection| selection.runtime)
        .unwrap_or_else(|| data.join("classification-runtime"));
    Ok(ClassificationAccelerationSettings {
        gpu_enabled: preference != DevicePreference::Cpu,
        preferred_gpu_id: preference.gpu_id().map(str::to_owned),
        available_gpus: classification_runtime::available_gpus(&runtime),
        status: classification_desktop::current_device()?,
    })
}

pub(crate) fn save(enabled: bool, id: Option<String>) -> Result<(), ScanError> {
    let preference = DevicePreference::from_selection(enabled, id)?;
    classification_runtime::while_retired(|| {
        installation_repository().set_preference(&installation_path(&storage_paths()?), &preference)
    })
}
