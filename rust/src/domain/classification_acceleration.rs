pub(crate) const GPU_UNAVAILABLE: &str = "classification_gpu_unavailable";

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum ClassificationComputeDevice {
    Cpu,
    Gpu { name: String },
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationDeviceStatus {
    pub device: ClassificationComputeDevice,
    pub active: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationGpu {
    pub id: String,
    pub name: String,
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub enum DevicePreference {
    #[default]
    Automatic,
    Cpu,
    Gpu(String),
}

impl DevicePreference {
    pub(crate) fn accepts(&self, id: &str, excluded: &[String]) -> bool {
        if excluded.iter().any(|failed| failed == id) {
            return false;
        }
        match self {
            Self::Automatic => true,
            Self::Cpu => false,
            Self::Gpu(selected) => selected == id,
        }
    }

    pub(crate) fn from_selection(
        enabled: bool,
        id: Option<String>,
    ) -> Result<Self, super::ScanError> {
        match (enabled, id) {
            (false, None) => Ok(Self::Cpu),
            (true, None) => Ok(Self::Automatic),
            (true, Some(id)) if id.len() == 64 && id.bytes().all(|b| b.is_ascii_hexdigit()) => {
                Ok(Self::Gpu(id))
            }
            _ => Err(super::ScanError::new(
                "classification_device_invalid",
                "Invalid image analysis device selection",
            )),
        }
    }

    pub(crate) fn gpu_id(&self) -> Option<&str> {
        match self {
            Self::Gpu(id) => Some(id),
            Self::Automatic | Self::Cpu => None,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationAccelerationSettings {
    pub gpu_enabled: bool,
    pub preferred_gpu_id: Option<String>,
    pub available_gpus: Vec<ClassificationGpu>,
    pub status: Option<ClassificationDeviceStatus>,
}
