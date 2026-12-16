use std::sync::Mutex;

use crate::application::viewer_source::external::{self, ExternalPhoto, ViewerNeighbors};
use crate::application::{self, ViewerSourceRequest};
use crate::domain::ScanError;
use crate::domain::photo_index::PhotoText;

#[flutter_rust_bridge::frb(opaque)]
pub struct ViewerSourceReadLease {
    inner: Mutex<Option<application::ViewerSourceLease>>,
}

pub fn inspect_external_photo(path: String) -> Result<ExternalPhoto, ScanError> {
    external::inspect(&path)
}

pub fn load_viewer_neighbors(path: String) -> Result<ViewerNeighbors, ScanError> {
    external::neighbors(&path)
}

pub fn acquire_external_photo(photo: ExternalPhoto) -> Result<ViewerSourceReadLease, ScanError> {
    external::acquire(&photo).map(|lease| ViewerSourceReadLease {
        inner: Mutex::new(Some(lease)),
    })
}

pub fn acquire_viewer_source(
    request: ViewerSourceRequest,
) -> Result<ViewerSourceReadLease, ScanError> {
    application::acquire_viewer_source(request).map(|lease| ViewerSourceReadLease {
        inner: Mutex::new(Some(lease)),
    })
}

impl ViewerSourceReadLease {
    pub fn source_path(&self) -> Result<String, ScanError> {
        let inner = self.inner.lock().map_err(|_| lease_error())?;
        inner
            .as_ref()
            .map(|lease| lease.path().to_owned())
            .ok_or_else(lease_error)
    }

    pub fn close(&self) -> Result<(), ScanError> {
        let lease = self.inner.lock().map_err(|_| lease_error())?.take();
        drop(lease);
        Ok(())
    }
}

fn lease_error() -> ScanError {
    ScanError::new(
        "viewer_source_lease_closed",
        "The original-image read lease is no longer available",
    )
}

#[flutter_rust_bridge::frb(opaque)]
pub struct ViewerTextRecognition {
    #[cfg(all(windows, feature = "classification-worker"))]
    read: crate::application::photo_index::viewer::ViewerTextRead,
}

pub fn create_viewer_text_recognition() -> ViewerTextRecognition {
    ViewerTextRecognition {
        #[cfg(all(windows, feature = "classification-worker"))]
        read: Default::default(),
    }
}

impl ViewerTextRecognition {
    pub fn recognize_external(
        &self,
        photo: ExternalPhoto,
        install: bool,
    ) -> Result<PhotoText, ScanError> {
        #[cfg(all(windows, feature = "classification-worker"))]
        return self.read.recognize(
            crate::application::photo_index::viewer::ViewerPhoto::External(Box::new(photo)),
            install,
        );
        #[cfg(not(all(windows, feature = "classification-worker")))]
        {
            let _ = (photo, install);
            Err(super::classification::unsupported())
        }
    }

    pub fn recognize_library(
        &self,
        request: ViewerSourceRequest,
        install: bool,
    ) -> Result<PhotoText, ScanError> {
        #[cfg(all(windows, feature = "classification-worker"))]
        return self.read.recognize(
            crate::application::photo_index::viewer::ViewerPhoto::Library(request),
            install,
        );
        #[cfg(not(all(windows, feature = "classification-worker")))]
        {
            let _ = (request, install);
            Err(super::classification::unsupported())
        }
    }

    pub fn download_progress(&self) -> (u64, u64, bool) {
        #[cfg(all(windows, feature = "classification-worker"))]
        return self.read.progress();
        #[cfg(not(all(windows, feature = "classification-worker")))]
        (0, 0, false)
    }

    pub fn cancel(&self) {
        #[cfg(all(windows, feature = "classification-worker"))]
        self.read.cancel();
    }
}
