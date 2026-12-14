use std::path::Path;

use crate::domain::ScanError;
#[cfg(all(windows, feature = "classification-worker"))]
use crate::domain::classification_acceleration::ClassificationDeviceStatus;
use crate::domain::classification_acceleration::DevicePreference;

pub(crate) trait ClassificationAccelerationRepository {
    fn preference(&self, path: &Path) -> Result<DevicePreference, ScanError>;
    fn set_preference(&self, path: &Path, preference: &DevicePreference) -> Result<(), ScanError>;
}

#[cfg(all(windows, feature = "classification-worker"))]
pub trait ClassificationDeviceObserver: Send + Sync {
    fn device_changed(&self, status: ClassificationDeviceStatus);
}
