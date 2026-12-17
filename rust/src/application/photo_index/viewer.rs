use super::production;
use super::scheduling::ImageTurn;
use crate::application::viewer_source::external::{self, ExternalPhoto};
use crate::application::{ViewerSourceLease, ViewerSourceRequest, acquire_viewer_source};
use crate::domain::ScanError;
use crate::domain::photo_index::{PhotoIndexKind, PhotoText};
use crate::ports::photo_index::PhotoAnalyzer;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};

pub(crate) enum ViewerPhoto {
    Library(ViewerSourceRequest),
    External(Box<ExternalPhoto>),
}

impl ViewerPhoto {
    fn open(&self) -> Result<ViewerSourceLease, ScanError> {
        match self {
            Self::Library(request) => acquire_viewer_source(request.clone()),
            Self::External(photo) => external::acquire(photo),
        }
    }
}

#[derive(Default)]
pub(crate) struct ViewerTextRead {
    cancelled: AtomicBool,
    started: AtomicBool,
    ready: AtomicBool,
    received: AtomicU64,
    total: AtomicU64,
}

impl ViewerTextRead {
    pub(crate) fn recognize(
        &self,
        photo: ViewerPhoto,
        install: bool,
    ) -> Result<PhotoText, ScanError> {
        if self.started.swap(true, Ordering::AcqRel) {
            return Err(ScanError::new(
                "photo_text_read_used",
                "This recognition request was already started",
            ));
        }
        self.check()?;
        let policy = production::policy(PhotoIndexKind::Text)?;
        let mut analyzer = production::analyzer(policy)?;
        analyzer.ensure_ready(install, &self.cancelled, &mut |received, total| {
            self.total.store(total, Ordering::Release);
            self.received.store(received, Ordering::Release);
        })?;
        self.ready.store(true, Ordering::Release);
        let _turn = ImageTurn::acquire(&self.cancelled)?;
        if !production::has_capacity() {
            return Err(ScanError::new(
                "photo_text_capacity",
                "Insufficient memory for text recognition",
            ));
        }
        // Only hold a source lease during decode and the final identity check.
        let text = analyzer.read_text(photo.open()?, &self.cancelled)?;
        self.check()?;
        let _current = photo.open()?;
        Ok(text)
    }

    pub(crate) fn progress(&self) -> (u64, u64, bool) {
        let ready = self.ready.load(Ordering::Acquire);
        let received = self.received.load(Ordering::Acquire);
        let total = self.total.load(Ordering::Acquire);
        (received, total, ready)
    }

    pub(crate) fn cancel(&self) {
        self.cancelled.store(true, Ordering::Release);
    }

    fn check(&self) -> Result<(), ScanError> {
        if self.cancelled.load(Ordering::Acquire) {
            return Err(ScanError::new(
                "photo_index_cancelled",
                "Text recognition cancelled",
            ));
        }
        Ok(())
    }
}
