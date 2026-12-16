use crate::domain::photo_index::{PhotoIndexKind, PhotoIndexProgress, PhotoIndexStage, PhotoText};
use crate::domain::{LibraryChangeLane, ScanError};
use crate::ports::photo_index::PhotoIndexStore;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

mod dispatch;
mod production;

fn store() -> Result<impl PhotoIndexStore, ScanError> {
    let storage = super::storage_paths()?;
    super::catalog_session::open_catalog(&storage.catalog_path, LibraryChangeLane::Recovery)
}

pub(crate) fn enabled(kind: PhotoIndexKind) -> Result<bool, ScanError> {
    store()?.index_enabled(kind)
}
pub(crate) fn counts(kind: PhotoIndexKind) -> Result<PhotoIndexProgress, ScanError> {
    store()?.index_counts(kind)
}
pub(crate) fn disable(kind: PhotoIndexKind, clear: bool) -> Result<(), ScanError> {
    let _lease = AnalysisLease::acquire()?;
    store()?.set_index_enabled(kind, false, clear)
}

pub(crate) fn photo_text(id: &str, generation: u64) -> Result<Option<PhotoText>, ScanError> {
    crate::domain::organization::validate_identifier(id)?;
    store()?.photo_text(id, generation)
}

static ACTIVE: AtomicBool = AtomicBool::new(false);
struct AnalysisLease;
impl AnalysisLease {
    fn acquire() -> Result<Self, ScanError> {
        ACTIVE
            .compare_exchange(false, true, Ordering::AcqRel, Ordering::Acquire)
            .map(|_| Self)
            .map_err(|_| ScanError::new("photo_index_busy", "An image analysis is still running"))
    }
}
impl Drop for AnalysisLease {
    fn drop(&mut self) {
        ACTIVE.store(false, Ordering::Release);
    }
}

#[derive(Default)]
struct Signals {
    cancel: AtomicBool,
    foreground_busy: AtomicBool,
    priority: Mutex<Option<String>>,
    progress: Mutex<PhotoIndexProgress>,
}
impl Signals {
    fn update(&self, action: impl FnOnce(&mut PhotoIndexProgress)) {
        action(&mut self.progress.lock().unwrap_or_else(|e| e.into_inner()));
    }
}

pub(crate) struct PhotoIndexTask {
    state: Arc<Signals>,
    worker: Mutex<Option<JoinHandle<()>>>,
}

impl PhotoIndexTask {
    pub(crate) fn start(
        kind: PhotoIndexKind,
        enable: bool,
        retry: bool,
    ) -> Result<Self, ScanError> {
        let lease = AnalysisLease::acquire()?;
        let state = Arc::new(Signals::default());
        let signals = Arc::clone(&state);
        let worker = thread::Builder::new()
            .name("ame-photo-index".into())
            .spawn(move || {
                let _lease = lease;
                let outcome =
                    std::panic::catch_unwind(|| dispatch::run(kind, enable, retry, &signals))
                        .unwrap_or_else(|_| {
                            Err(ScanError::new(
                                "photo_index_interrupted",
                                "Photo analysis stopped unexpectedly",
                            ))
                        });
                signals.update(|value| {
                    if signals.cancel.load(Ordering::Acquire) {
                        value.stage = PhotoIndexStage::Cancelled;
                    } else {
                        match outcome {
                            Ok(stage) => value.stage = stage,
                            Err(error) => {
                                value.stage = PhotoIndexStage::Failed;
                                value.issue = Some(error.code);
                            }
                        }
                    }
                });
            })
            .map_err(|error| ScanError::new("photo_index_unavailable", error.to_string()))?;
        Ok(Self {
            state,
            worker: Mutex::new(Some(worker)),
        })
    }

    pub(crate) fn progress(&self, foreground_busy: bool) -> PhotoIndexProgress {
        self.state
            .foreground_busy
            .store(foreground_busy, Ordering::Release);
        self.state
            .progress
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .clone()
    }

    pub(crate) fn prioritize(&self, location: String) -> Result<(), ScanError> {
        crate::domain::organization::validate_identifier(&location)?;
        *self
            .state
            .priority
            .lock()
            .unwrap_or_else(|e| e.into_inner()) = Some(location);
        Ok(())
    }

    pub(crate) fn close(&self) -> Result<(), ScanError> {
        self.state.cancel.store(true, Ordering::Release);
        let worker = self.worker.lock().unwrap_or_else(|e| e.into_inner()).take();
        if let Some(worker) = worker {
            worker.join().map_err(|_| {
                ScanError::new("photo_index_interrupted", "Analysis worker failed to join")
            })?;
        }
        Ok(())
    }
}

impl Drop for PhotoIndexTask {
    fn drop(&mut self) {
        let _ = self.close();
    }
}
