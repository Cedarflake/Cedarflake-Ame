mod faces;
mod ocr;
mod source;
mod worker;

use std::path::Path;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::time::Duration;

use super::RuntimeError;
use super::installation;
use super::protocol::{self, Frame, Request};
use super::transport::Transport;
use crate::domain::ScanError;
use crate::domain::photo_index::{IndexPolicy, PhotoIndexKind, PhotoObservation};
pub(super) use source::ModelSource;
pub(super) use worker::serve;

static NEXT_SESSION: AtomicU64 = AtomicU64::new(1);

pub(crate) struct VisionSession {
    transport: Transport,
    session: u64,
    kind: PhotoIndexKind,
    sequence: u64,
}

impl VisionSession {
    pub(crate) fn needs_download(kind: PhotoIndexKind, models: &Path) -> Result<bool, ScanError> {
        let source = ModelSource::for_kind(kind, false)
            .ok_or_else(|| failure(RuntimeError::Configuration))?;
        source.needs_download(models)
    }

    pub(crate) fn prepare(
        policy: IndexPolicy,
        models: &Path,
        data: &Path,
        install: bool,
        cancel: &AtomicBool,
        progress: &mut dyn FnMut(u64, u64),
    ) -> Result<(), ScanError> {
        let source = ModelSource::for_kind(policy.kind, install && !policy.bundled)
            .ok_or_else(|| failure(RuntimeError::Configuration))?;
        if policy.bundled {
            return installation::verify_bundled_vision(
                &models.join(source.directory()),
                &data.join("classification-runtime"),
                source,
                cancel,
            );
        }
        if !install && source.needs_download(models)? {
            return Err(source.missing());
        }
        installation::prepare_vision(
            &models.join(source.directory()),
            &data.join("classification-runtime"),
            source,
            cancel,
            progress,
        )
    }

    pub(crate) fn start(
        kind: PhotoIndexKind,
        models: &Path,
        data: &Path,
        cancel: &AtomicBool,
    ) -> Result<Self, ScanError> {
        let source = ModelSource::for_kind(kind, false)
            .ok_or_else(|| failure(RuntimeError::Configuration))?;
        let executable = data.with_file_name("cedarflake_ame_classification_worker.exe");
        let session = NEXT_SESSION.fetch_add(1, Ordering::Relaxed);
        let mut worker = Self {
            transport: Transport::start(&executable, 768 * 1024 * 1024).map_err(failure)?,
            session,
            kind,
            sequence: 0,
        };
        worker.exchange(
            Request::StartVision {
                version: protocol::VERSION,
                session,
                kind,
                models: models.join(source.directory()),
                runtime: data.join("classification-runtime"),
            },
            Vec::new(),
            cancel,
        )?;
        Ok(worker)
    }

    pub(crate) fn read(
        &mut self,
        image: image::RgbImage,
        cancel: &AtomicBool,
    ) -> Result<PhotoObservation, ScanError> {
        self.sequence = self
            .sequence
            .checked_add(1)
            .ok_or_else(|| failure(RuntimeError::Protocol))?;
        let bytes = self.exchange(
            Request::ReadPhoto {
                session: self.session,
                request: self.sequence,
                width: image.width(),
                height: image.height(),
            },
            image.into_raw(),
            cancel,
        )?;
        serde_json::from_slice::<PhotoObservation>(&bytes)
            .ok()
            .filter(|data| data.kind() == self.kind && data.valid())
            .ok_or_else(|| failure(RuntimeError::Protocol))
    }
    fn exchange(
        &mut self,
        message: Request,
        payload: Vec<u8>,
        cancel: &AtomicBool,
    ) -> Result<Vec<u8>, ScanError> {
        let expected = message.expected_response();
        let frame = self
            .transport
            .request(Frame { message, payload }, Duration::from_secs(45), cancel)
            .map_err(failure)?;
        frame
            .message
            .validate(self.session, expected)
            .map_err(failure)?;
        Ok(frame.payload)
    }
}

fn failure(error: RuntimeError) -> ScanError {
    ScanError::new("photo_index_worker_failed", error.to_string())
}
