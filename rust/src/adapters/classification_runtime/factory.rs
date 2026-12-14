use std::path::PathBuf;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::domain::ScanError;
use crate::domain::classification::{ImageFeature, ModelCompatibility, TextFeature};
use crate::domain::classification_acceleration::{
    ClassificationComputeDevice, ClassificationDeviceStatus, ClassificationGpu, DevicePreference,
};
use crate::ports::classification_acceleration::ClassificationDeviceObserver;
use crate::ports::classification_encoder::{
    ClassificationEncoder, ClassificationEncoderFactory, ClassificationEncoderKind,
};

use super::{
    EncoderBackend, EncoderKind, RuntimeError, WorkerConfiguration, WorkerSession, binaries,
    manifest,
};

#[derive(Clone, Default)]
pub struct LocalClassificationEncoderFactory {
    pub executable: PathBuf,
    pub model_directory: PathBuf,
    pub runtime_directory: PathBuf,
    pub backend: EncoderBackend,
    pub observer: Option<Arc<dyn ClassificationDeviceObserver>>,
    pub device_name: Option<String>,
}

impl LocalClassificationEncoderFactory {
    pub fn recognizes_model(&self, model: ModelCompatibility) -> bool {
        [&*binaries::X64, &*binaries::ARM64]
            .into_iter()
            .any(|runtime| {
                [
                    EncoderBackend::Cpu,
                    EncoderBackend::DirectMl { device_id: 0 },
                ]
                .into_iter()
                .any(|backend| {
                    model == manifest::pipeline(runtime, backend)
                        || model == manifest::legacy_pipeline(runtime, backend)
                })
            })
    }

    pub(crate) fn available_gpus(runtime: &std::path::Path) -> Vec<ClassificationGpu> {
        gpu_candidates(runtime)
            .into_iter()
            .map(|gpu| ClassificationGpu {
                id: gpu.id,
                name: gpu.name,
            })
            .collect()
    }

    pub(crate) fn select_device(
        mut self,
        preference: &DevicePreference,
        excluded: &[String],
    ) -> (Self, Option<String>) {
        self.backend = EncoderBackend::Cpu;
        self.device_name = None;
        let mut selected = None;
        if *preference != DevicePreference::Cpu && excluded.len() < 32 {
            let candidates = gpu_candidates(&self.runtime_directory);
            if let Some(device) = candidates
                .into_iter()
                .find(|gpu| preference.accepts(&gpu.id, excluded))
            {
                self.backend = EncoderBackend::DirectMl {
                    device_id: device.index,
                };
                self.device_name = Some(device.name);
                selected = Some(device.id);
            }
        }
        if let Some(observer) = &self.observer {
            observer.device_changed(ClassificationDeviceStatus {
                device: self.device(),
                active: false,
            });
        }
        (self, selected)
    }

    fn device(&self) -> ClassificationComputeDevice {
        match self.backend {
            EncoderBackend::Cpu => ClassificationComputeDevice::Cpu,
            EncoderBackend::DirectMl { .. } => ClassificationComputeDevice::Gpu {
                name: self.device_name.clone().unwrap_or_else(|| "GPU".into()),
            },
        }
    }
}

fn gpu_candidates(runtime: &std::path::Path) -> Vec<super::device::GpuDevice> {
    let directory = runtime.with_file_name("classification-accelerator");
    let runtime = binaries::native();
    if [&runtime.gpu, &runtime.gpu_provider, &runtime.directml]
        .iter()
        .any(|artifact| !directory.join(artifact.name).is_file())
    {
        return Vec::new();
    }
    super::device::candidates()
}

impl ClassificationEncoderFactory for LocalClassificationEncoderFactory {
    type Encoder = LocalClassificationEncoder;

    fn compatibility(&self) -> ModelCompatibility {
        manifest::compatibility_for(self.backend)
    }

    fn create(
        &self,
        kind: ClassificationEncoderKind,
    ) -> Result<LocalClassificationEncoder, ScanError> {
        Ok(LocalClassificationEncoder {
            configuration: Some(WorkerConfiguration {
                executable: self.executable.clone(),
                model_directory: self.model_directory.clone(),
                runtime_directory: self.runtime_directory.clone(),
                backend: if kind == ClassificationEncoderKind::Image {
                    self.backend
                } else {
                    EncoderBackend::Cpu
                },
                encoder: match kind {
                    ClassificationEncoderKind::Image => EncoderKind::Image,
                    ClassificationEncoderKind::Text => EncoderKind::Text,
                },
            }),
            session: None,
            observer: if kind == ClassificationEncoderKind::Image {
                self.observer.clone()
            } else {
                None
            },
            device: if kind == ClassificationEncoderKind::Image {
                self.device()
            } else {
                ClassificationComputeDevice::Cpu
            },
        })
    }
}

pub struct LocalClassificationEncoder {
    configuration: Option<WorkerConfiguration>,
    session: Option<WorkerSession>,
    observer: Option<Arc<dyn ClassificationDeviceObserver>>,
    device: ClassificationComputeDevice,
}

impl ClassificationEncoder for LocalClassificationEncoder {
    fn initialize(&mut self, cancelled: &AtomicBool) -> Result<(), ScanError> {
        if cancelled.load(Ordering::Acquire) {
            return Err(runtime_error(RuntimeError::Cancelled));
        }
        let configuration = self
            .configuration
            .take()
            .ok_or_else(|| runtime_error(RuntimeError::Configuration))?;
        self.session = Some(WorkerSession::prepare(&configuration).map_err(runtime_error)?);
        self.session
            .as_mut()
            .expect("the process is owned before initialization")
            .initialize(configuration, cancelled)
            .map_err(|error| encoder_error(&self.device, cancelled, error))?;
        if let Some(observer) = &self.observer {
            observer.device_changed(ClassificationDeviceStatus {
                device: self.device.clone(),
                active: true,
            });
        }
        Ok(())
    }

    fn encode_prepared_image(
        &mut self,
        pixels: &[f32],
        cancelled: &AtomicBool,
    ) -> Result<ImageFeature, ScanError> {
        self.session
            .as_mut()
            .ok_or_else(|| runtime_error(RuntimeError::RuntimeUnavailable))?
            .encode_prepared_image(pixels, cancelled)
            .map_err(|error| encoder_error(&self.device, cancelled, error))
    }

    fn encode_description(
        &mut self,
        description: &str,
        cancelled: &AtomicBool,
    ) -> Result<TextFeature, ScanError> {
        self.session
            .as_mut()
            .ok_or_else(|| runtime_error(RuntimeError::RuntimeUnavailable))?
            .encode_description(description, cancelled)
            .map_err(runtime_error)
    }

    fn retire(&mut self) -> Result<(), ScanError> {
        if let Some(session) = &mut self.session {
            session.retire_process().map_err(runtime_error)?;
        }
        if let Some(observer) = &self.observer {
            observer.device_changed(ClassificationDeviceStatus {
                device: self.device.clone(),
                active: false,
            });
        }
        Ok(())
    }

    fn is_retired(&self) -> bool {
        self.session.as_ref().is_none_or(WorkerSession::is_retired)
    }
}

fn encoder_error(
    device: &ClassificationComputeDevice,
    cancelled: &AtomicBool,
    error: RuntimeError,
) -> ScanError {
    let lost_worker = matches!(&error, RuntimeError::Io(io) if matches!(
        io.kind(), std::io::ErrorKind::BrokenPipe | std::io::ErrorKind::UnexpectedEof
    ));
    let execution_failed = matches!(
        error,
        RuntimeError::RuntimeUnavailable
            | RuntimeError::Inference
            | RuntimeError::TimedOut
            | RuntimeError::Exited
    );
    if matches!(device, ClassificationComputeDevice::Gpu { .. })
        && !cancelled.load(Ordering::Acquire)
        && (execution_failed || lost_worker)
    {
        return ScanError::new(
            crate::domain::classification_acceleration::GPU_UNAVAILABLE,
            error.to_string(),
        );
    }
    runtime_error(error)
}

pub(super) fn runtime_error(error: RuntimeError) -> ScanError {
    let code = match error {
        RuntimeError::Cancelled => "classification_cancelled",
        RuntimeError::ArtifactMismatch | RuntimeError::UnsafeArtifact => {
            "classification_artifact_rejected"
        }
        RuntimeError::Configuration | RuntimeError::InvalidInput => "classification_input_rejected",
        RuntimeError::RuntimeUnavailable => "classification_runtime_unavailable",
        RuntimeError::TimedOut => "classification_worker_timeout",
        RuntimeError::Io(_) | RuntimeError::Exited => "classification_worker_exited",
        RuntimeError::Inference | RuntimeError::Protocol => "classification_worker_failed",
    };
    ScanError::new(code, error.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::classification_acceleration::GPU_UNAVAILABLE;

    #[test]
    fn failure_is_scoped_to_gpu_execution_and_respects_cancellation() {
        let gpu = ClassificationComputeDevice::Gpu {
            name: "adapter".into(),
        };
        let cpu = ClassificationComputeDevice::Cpu;
        let cancelled = AtomicBool::new(false);
        for error in [
            RuntimeError::RuntimeUnavailable,
            RuntimeError::Inference,
            RuntimeError::TimedOut,
            RuntimeError::Exited,
            RuntimeError::Io(std::io::ErrorKind::BrokenPipe.into()),
        ] {
            assert_eq!(encoder_error(&gpu, &cancelled, error).code, GPU_UNAVAILABLE);
        }
        assert_eq!(
            encoder_error(&cpu, &cancelled, RuntimeError::Inference).code,
            "classification_worker_failed"
        );
        assert_eq!(
            encoder_error(&gpu, &cancelled, RuntimeError::ArtifactMismatch).code,
            "classification_artifact_rejected"
        );
        cancelled.store(true, Ordering::Release);
        assert_ne!(
            encoder_error(&gpu, &cancelled, RuntimeError::Exited).code,
            GPU_UNAVAILABLE
        );
    }

    #[test]
    fn automatic_exhausts_candidates_and_manual_selection_never_uses_a_different_gpu() {
        let select = |preference: DevicePreference, excluded: &[String]| {
            ["discrete", "integrated"]
                .into_iter()
                .find(|id| preference.accepts(id, excluded))
        };
        let failed = ["discrete".to_string(), "integrated".to_string()];
        assert_eq!(
            select(DevicePreference::Automatic, &failed[..1]),
            Some("integrated")
        );
        assert_eq!(select(DevicePreference::Automatic, &failed), None);
        assert_eq!(
            select(DevicePreference::Gpu("integrated".into()), &[]),
            Some("integrated")
        );
        assert_eq!(
            select(DevicePreference::Gpu("discrete".into()), &failed[..1]),
            None
        );
        assert_eq!(select(DevicePreference::Gpu("missing".into()), &[]), None);
        assert_eq!(select(DevicePreference::Cpu, &[]), None);
    }
}
