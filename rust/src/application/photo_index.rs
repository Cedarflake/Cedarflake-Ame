use crate::domain::photo_index::{
    PhotoIndexConfiguration, PhotoIndexKind, PhotoIndexProgress, PhotoIndexStage, PhotoText,
};
use crate::domain::{LibraryChangeLane, ScanError};
use crate::ports::photo_index::PhotoIndexStore;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};

mod dispatch;
pub(crate) mod people;
mod production;
mod scheduling;
pub(crate) mod viewer;
use scheduling::AnalysisLease;

fn store() -> Result<impl PhotoIndexStore, ScanError> {
    let storage = super::storage_paths()?;
    super::catalog_session::open_catalog(&storage.catalog_path, LibraryChangeLane::Recovery)
}

pub(crate) fn configuration(kind: PhotoIndexKind) -> Result<PhotoIndexConfiguration, ScanError> {
    let policy = production::policy(kind)?;
    Ok(PhotoIndexConfiguration {
        enabled: store()?.index_enabled(policy)?,
        bundled: policy.bundled,
    })
}
pub(crate) use production::needs_download;

pub(crate) fn counts(kind: PhotoIndexKind) -> Result<PhotoIndexProgress, ScanError> {
    store()?.index_counts(kind)
}
pub(crate) fn disable(kind: PhotoIndexKind, clear: bool) -> Result<(), ScanError> {
    let _lease = AnalysisLease::acquire(kind)?;
    store()?.set_index_enabled(kind, false, clear)
}

pub(crate) fn photo_text(id: &str, generation: u64) -> Result<Option<PhotoText>, ScanError> {
    crate::domain::organization::validate_identifier(id)?;
    store()?.photo_text(id, generation)
}

pub(crate) fn photo_places(
    cursor: u64,
    offset: u32,
) -> Result<crate::domain::photo_place::PhotoPlacePage, ScanError> {
    use crate::domain::photo_place::{PAGE_SIZE, PhotoPlaceGroup, PhotoPlacePage};
    let mut rows = store()?.place_summaries(cursor, offset)?;
    let next_offset = (rows.len() > PAGE_SIZE as usize)
        .then(|| offset.checked_add(PAGE_SIZE))
        .flatten();
    rows.truncate(PAGE_SIZE as usize);
    let groups = rows
        .into_iter()
        .map(|row| {
            Ok(PhotoPlaceGroup {
                area: production::area(row.area_id)?,
                files: row.files,
                cover: row.cover,
            })
        })
        .collect::<Result<Vec<_>, ScanError>>()?;
    Ok(PhotoPlacePage {
        groups,
        next_offset,
    })
}

pub(crate) fn photo_coordinates(
    location: &str,
    generation: u64,
) -> Result<Option<crate::domain::photo_place::PhotoCoordinates>, ScanError> {
    crate::domain::organization::validate_identifier(location)?;
    store()?.photo_coordinates(location, generation)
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
        activation: crate::domain::photo_index::PhotoIndexActivation,
        retry: bool,
    ) -> Result<Self, ScanError> {
        let lease = AnalysisLease::acquire(kind)?;
        let state = Arc::new(Signals::default());
        let signals = Arc::clone(&state);
        let worker = thread::Builder::new()
            .name("ame-photo-index".into())
            .spawn(move || {
                let _lease = lease;
                let outcome =
                    std::panic::catch_unwind(|| dispatch::run(kind, activation, retry, &signals))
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
