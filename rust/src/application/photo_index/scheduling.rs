use crate::domain::{ScanError, photo_index::PhotoIndexKind};
use std::collections::VecDeque;
use std::sync::{
    Condvar, Mutex,
    atomic::{AtomicBool, Ordering},
};
use std::time::Duration;

static RUNNING: Mutex<Vec<PhotoIndexKind>> = Mutex::new(Vec::new());
static READY: Condvar = Condvar::new();
static QUEUE: Mutex<VecDeque<PhotoIndexKind>> = Mutex::new(VecDeque::new());

pub(super) struct AnalysisLease(PhotoIndexKind);
impl AnalysisLease {
    pub(super) fn acquire(kind: PhotoIndexKind) -> Result<Self, ScanError> {
        let mut active = RUNNING.lock().unwrap_or_else(|e| e.into_inner());
        if active.contains(&kind) {
            return Err(ScanError::new(
                "photo_index_busy",
                "This analysis is already running",
            ));
        }
        active.push(kind);
        Ok(Self(kind))
    }
}
impl Drop for AnalysisLease {
    fn drop(&mut self) {
        RUNNING
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .retain(|&other| other != self.0);
    }
}

// A job keeps its progress and model session, but hands off the decode budget
// after every image. The queue lock is never held while reading a source.
pub(super) struct ImageTurn;
impl ImageTurn {
    pub(super) fn acquire(kind: PhotoIndexKind, cancel: &AtomicBool) -> Result<Self, ScanError> {
        let mut queue = QUEUE.lock().unwrap_or_else(|e| e.into_inner());
        queue.push_back(kind);
        loop {
            if cancel.load(Ordering::Acquire) {
                queue.retain(|&other| other != kind);
                READY.notify_all();
                return Err(ScanError::new(
                    "photo_index_cancelled",
                    "Image indexing cancelled",
                ));
            }
            if queue.front() == Some(&kind) {
                return Ok(Self);
            }
            queue = READY
                .wait_timeout(queue, Duration::from_millis(60))
                .unwrap_or_else(|e| e.into_inner())
                .0;
        }
    }
}
impl Drop for ImageTurn {
    fn drop(&mut self) {
        QUEUE.lock().unwrap_or_else(|e| e.into_inner()).pop_front();
        READY.notify_all();
    }
}

#[test]
fn photo_index_scheduling_keeps_distinct_kinds_independent_and_retires_cancellation() {
    use PhotoIndexKind::{Quality, Text};
    let _text = AnalysisLease::acquire(Text).unwrap();
    let _quality = AnalysisLease::acquire(Quality).unwrap();
    assert!(AnalysisLease::acquire(Text).is_err());
    let turn = ImageTurn::acquire(Text, &AtomicBool::new(false)).unwrap();
    assert!(ImageTurn::acquire(Quality, &AtomicBool::new(true)).is_err());
    drop(turn);
    let _next = ImageTurn::acquire(Quality, &AtomicBool::new(false)).unwrap();
}
