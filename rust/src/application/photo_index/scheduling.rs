use super::Signals;
use crate::domain::{ScanError, photo_index::PhotoIndexKind};
use std::collections::VecDeque;
use std::sync::{
    Condvar, Mutex,
    atomic::{AtomicBool, AtomicU64, Ordering},
};
use std::time::Duration;

static RUNNING: Mutex<Vec<PhotoIndexKind>> = Mutex::new(Vec::new());
static READY: Condvar = Condvar::new();
static NEXT_TURN: AtomicU64 = AtomicU64::new(0);
static QUEUE: Mutex<VecDeque<u64>> = Mutex::new(VecDeque::new());
const WAIT_INTERVAL: Duration = Duration::from_millis(60);

impl Signals {
    pub(super) fn check(&self) -> Result<(), ScanError> {
        if self.cancel.load(Ordering::Acquire) {
            return Err(cancelled());
        }
        Ok(())
    }

    pub(super) fn wait_for_idle(&self) -> Result<(), ScanError> {
        loop {
            self.check()?;
            if !self.foreground_busy.load(Ordering::Acquire) {
                return Ok(());
            }
            std::thread::sleep(WAIT_INTERVAL);
        }
    }
}

fn cancelled() -> ScanError {
    ScanError::new("photo_index_cancelled", "Image indexing cancelled")
}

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
    /// The viewer may have become active while this index waited in the FIFO.
    /// Return the turn before the caller waits and reloads the same candidate.
    pub(super) fn for_index(signals: &Signals) -> Result<Option<Self>, ScanError> {
        let turn = Self::acquire(&signals.cancel)?;
        if signals.foreground_busy.load(Ordering::Acquire) {
            return Ok(None);
        }
        Ok(Some(turn))
    }

    pub(super) fn acquire(cancel: &AtomicBool) -> Result<Self, ScanError> {
        // The viewer and background index can request text recognition concurrently.
        let ticket = NEXT_TURN.fetch_add(1, Ordering::Relaxed);
        let mut queue = QUEUE.lock().unwrap_or_else(|e| e.into_inner());
        queue.push_back(ticket);
        loop {
            if cancel.load(Ordering::Acquire) {
                queue.retain(|&other| other != ticket);
                READY.notify_all();
                return Err(cancelled());
            }
            if queue.front() == Some(&ticket) {
                return Ok(Self);
            }
            queue = READY
                .wait_timeout(queue, WAIT_INTERVAL)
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
    let turn = ImageTurn::acquire(&AtomicBool::new(false)).unwrap();
    assert!(ImageTurn::acquire(&AtomicBool::new(true)).is_err());
    drop(turn);
    let _next = ImageTurn::acquire(&AtomicBool::new(false)).unwrap();
}

#[test]
fn queued_photo_index_yields_to_the_viewer_and_can_reacquire_after_idle() {
    let signals = Signals::default();
    let first = ImageTurn::acquire(&signals.cancel).unwrap();
    std::thread::scope(|scope| {
        let queued = scope.spawn(|| ImageTurn::for_index(&signals).unwrap().is_none());
        let deadline = std::time::Instant::now() + Duration::from_secs(5);
        while QUEUE.lock().unwrap().len() < 2 {
            assert!(std::time::Instant::now() < deadline, "index did not queue");
            std::thread::yield_now();
        }
        signals.foreground_busy.store(true, Ordering::Release);
        drop(first);
        assert!(queued.join().unwrap());
    });

    let viewer = ImageTurn::acquire(&signals.cancel).unwrap();
    drop(viewer);
    signals.foreground_busy.store(false, Ordering::Release);
    assert!(ImageTurn::for_index(&signals).unwrap().is_some());

    signals.foreground_busy.store(true, Ordering::Release);
    signals.cancel.store(true, Ordering::Release);
    assert_eq!(
        signals.wait_for_idle().unwrap_err().code,
        "photo_index_cancelled"
    );
}
