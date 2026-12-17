mod location;
mod places;
mod quality;

use super::classification_image_input::pixels;
use super::classification_runtime::vision::VisionSession;
use super::{PreviewPublicationGuard, open_viewer_source_guard};
use crate::domain::exact_duplicates::{FingerprintCandidate, MAX_FINGERPRINT_SOURCE_BYTES};
use crate::domain::photo_index::{IndexPolicy, PhotoIndexKind, PhotoObservation, PhotoText};
use crate::domain::{ExpectedFileState, ScanError};
use crate::ports::photo_index::{PhotoAnalyzer, PhotoIndexResources};
use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;

pub(crate) struct LocalPhotoResources;

impl PhotoIndexResources for LocalPhotoResources {
    type Analyzer = LocalPhotoAnalyzer;
    fn bundled(&self, data: &Path) -> Result<bool, ScanError> {
        super::application_updates::bundled_models(data)
    }

    fn needs_download(&self, kind: PhotoIndexKind, models: &Path) -> Result<bool, ScanError> {
        VisionSession::needs_download(kind, models)
    }

    fn area(&self, id: u32) -> Result<crate::domain::photo_place::PhotoPlace, ScanError> {
        places::area(id)
    }

    fn analyzer(&self, policy: IndexPolicy, models: PathBuf, data: PathBuf) -> Self::Analyzer {
        LocalPhotoAnalyzer {
            policy,
            models,
            data,
            worker: None,
        }
    }
}

pub(crate) struct LocalPhotoAnalyzer {
    policy: IndexPolicy,
    models: PathBuf,
    data: PathBuf,
    worker: Option<VisionSession>,
}

impl PhotoAnalyzer for LocalPhotoAnalyzer {
    type Proof = PreviewPublicationGuard;

    fn ensure_ready(
        &mut self,
        install: bool,
        cancel: &AtomicBool,
        progress: &mut dyn FnMut(u64, u64),
    ) -> Result<(), ScanError> {
        if matches!(
            self.policy.kind,
            PhotoIndexKind::Quality | PhotoIndexKind::Places
        ) {
            return Ok(());
        }
        VisionSession::prepare(
            self.policy,
            &self.models,
            &self.data,
            install,
            cancel,
            progress,
        )
    }

    fn revalidate(&self, candidate: &FingerprintCandidate) -> Result<Self::Proof, ScanError> {
        let source = &candidate.location;
        let root = &candidate.root;
        let identity = root
            .publication_root_identity
            .as_ref()
            .ok_or_else(unavailable)?;
        if source.file_size == 0
            || source.file_size > MAX_FINGERPRINT_SOURCE_BYTES
            || source.file_identity.is_none()
        {
            return Err(unavailable());
        }
        let expected = ExpectedFileState {
            absolute_path: source.absolute_path.clone(),
            file_size: source.file_size,
            modified_unix_ms: source.modified_unix_ms,
            file_identity: source.file_identity.clone(),
            source_revision: source.source_revision.clone(),
        };
        open_viewer_source_guard(
            &expected,
            Path::new(&root.root_path),
            Path::new(&source.relative_path),
            identity,
        )
        .map(|(_, guard)| guard)
        .map_err(|issue| ScanError::new(issue.code, issue.message))
    }

    fn read_text(
        &mut self,
        input: impl std::io::Read + std::io::Seek,
        cancel: &AtomicBool,
    ) -> Result<PhotoText, ScanError> {
        let image = pixels::decode(input, cancel)?;
        let PhotoObservation::Text(lines) = self.infer(image, cancel)? else {
            return Err(unavailable());
        };
        Ok(PhotoText { lines, issue: None })
    }

    fn analyze(
        &mut self,
        candidate: &FingerprintCandidate,
        cancel: &AtomicBool,
    ) -> Result<PhotoObservation, ScanError> {
        if self.policy.kind == PhotoIndexKind::Places {
            let source = self.revalidate(candidate)?;
            return location::inspect(source.source_file()).map(PhotoObservation::Location);
        }
        if self.policy.kind == PhotoIndexKind::Quality {
            let size = (candidate.location.width, candidate.location.height);
            let image = {
                let source = self.revalidate(candidate)?;
                pixels::sample(source.source_file(), size, quality::EDGE, cancel)?
            };
            return quality::measure(image, size, cancel).map(PhotoObservation::Quality);
        }
        let image = {
            let source = self.revalidate(candidate)?;
            pixels::decode(source.source_file(), cancel)?
        };
        self.infer(image, cancel)
    }
}

impl LocalPhotoAnalyzer {
    fn infer(
        &mut self,
        image: image::DynamicImage,
        cancel: &AtomicBool,
    ) -> Result<PhotoObservation, ScanError> {
        let rgb = if image.width().max(image.height()) > 1920 {
            image
                .resize(1920, 1920, image::imageops::FilterType::Triangle)
                .into_rgb8()
        } else {
            image.into_rgb8()
        };
        if self.worker.is_none() {
            self.worker = Some(VisionSession::start(
                self.policy.kind,
                &self.models,
                &self.data,
                cancel,
            )?);
        }
        self.worker
            .as_mut()
            .ok_or_else(unavailable)?
            .read(rgb, cancel)
    }
}

fn unavailable() -> ScanError {
    ScanError::new(
        "photo_index_unavailable",
        "The source has no current local identity",
    )
}
