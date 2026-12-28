use std::sync::atomic::Ordering;
use std::time::{Duration, Instant};

use crate::application::background_analysis::{
    self, BackgroundAnalysisGate, BackgroundAnalysisLease,
};
use crate::domain::ScanError;
use crate::domain::similar_images::{
    SimilarAnalysisPhase, SimilarAnalysisProgress, SimilarAnalysisRun,
};
use crate::ports::exact_duplicates::ExactContentReader;
use crate::ports::similar_images::{SimilarAnalysisRepository, SimilarImageReader};

use super::AnalysisControl;

mod matching;
mod source;

pub(super) fn analyze(
    repository: &mut impl SimilarAnalysisRepository,
    fingerprints: &impl ExactContentReader,
    images: &impl SimilarImageReader,
    run: &SimilarAnalysisRun,
    control: &AnalysisControl,
    emit: &mut impl FnMut(SimilarAnalysisProgress),
) -> Result<SimilarAnalysisProgress, ScanError> {
    let mut progress = SimilarAnalysisProgress::running(run.run_id.clone());
    repository.begin_similarity(run)?;
    emit(progress.clone());
    let result = execute(
        repository,
        fingerprints,
        images,
        run,
        control,
        &mut progress,
        emit,
    );
    progress.current_path = None;
    progress.phase = match &result {
        Err(issue) => {
            progress.issue_code = Some(issue.code.clone());
            SimilarAnalysisPhase::Failed
        }
        Ok(()) if control.cancelled.load(Ordering::Acquire) => SimilarAnalysisPhase::Cancelled,
        Ok(()) => SimilarAnalysisPhase::Completed,
    };
    if let Err(issue) = repository.finish_similarity(run, &progress) {
        progress.phase = SimilarAnalysisPhase::Failed;
        progress.issue_code = Some(issue.code.clone());
        emit(progress);
        return Err(issue);
    }
    emit(progress.clone());
    result.map(|()| progress)
}

fn execute(
    repository: &mut impl SimilarAnalysisRepository,
    fingerprints: &impl ExactContentReader,
    images: &impl SimilarImageReader,
    run: &SimilarAnalysisRun,
    control: &AnalysisControl,
    progress: &mut SimilarAnalysisProgress,
    emit: &mut impl FnMut(SimilarAnalysisProgress),
) -> Result<(), ScanError> {
    let mut after = String::new();
    let mut renewal = Instant::now();
    let mut last_emit = Instant::now();
    loop {
        if !admit(repository, run, control, &mut renewal)? {
            return Ok(());
        }
        let sources = repository.load_similarity_sources(&after)?;
        if sources.is_empty() {
            break;
        }
        for source in sources {
            let Some(turn) = acquire_source(background_analysis::shared(), control, || {
                admit(repository, run, control, &mut renewal)
            })?
            else {
                return Ok(());
            };
            after.clone_from(&source.candidate.location.location_id);
            progress.current_path = Some(source.candidate.location.display_path.clone());
            if !source::analyze(
                repository,
                fingerprints,
                images,
                run,
                source,
                &control.cancelled,
                progress,
            )? {
                return Ok(());
            }
            drop(turn);
            matching::advance(repository, run, control, &mut renewal)?;
            if last_emit.elapsed() >= Duration::from_millis(100) {
                emit(progress.clone());
                last_emit = Instant::now();
            }
        }
    }
    progress.current_path = None;
    while matching::advance(repository, run, control, &mut renewal)? {
        if last_emit.elapsed() >= Duration::from_millis(100) {
            emit(progress.clone());
            last_emit = Instant::now();
        }
    }
    Ok(())
}

fn acquire_source<'a>(
    gate: &'a BackgroundAnalysisGate,
    control: &AnalysisControl,
    mut ready: impl FnMut() -> Result<bool, ScanError>,
) -> Result<Option<BackgroundAnalysisLease<'a>>, ScanError> {
    while ready()? {
        let Some(turn) = gate.acquire(&control.cancelled)? else {
            return Ok(None);
        };
        if !control.suspended.load(Ordering::Acquire) {
            return Ok(Some(turn));
        }
        // Demand arrived while another reader owned the gate. Release our
        // turn before waiting with lease renewal for this same source.
        drop(turn);
    }
    Ok(None)
}

fn admit(
    repository: &mut impl SimilarAnalysisRepository,
    run: &SimilarAnalysisRun,
    control: &AnalysisControl,
    renewal: &mut Instant,
) -> Result<bool, ScanError> {
    loop {
        if control.cancelled.load(Ordering::Acquire) {
            return Ok(false);
        }
        if renewal.elapsed() >= Duration::from_secs(5) {
            repository.renew_similarity(run)?;
            *renewal = Instant::now();
        }
        if !control.suspended.load(Ordering::Acquire) {
            return Ok(true);
        }
        std::thread::sleep(Duration::from_millis(25));
    }
}

#[test]
fn suspended_similarity_releases_the_queued_turn_before_readmission() {
    use std::sync::mpsc;

    let gate = BackgroundAnalysisGate::default();
    let control = AnalysisControl::default();
    let first = gate.acquire(&control.cancelled).unwrap().unwrap();
    let timeout = Duration::from_secs(5);
    let (admitted, ready) = mpsc::channel();
    let (resume, resumed) = mpsc::channel();
    std::thread::scope(|scope| {
        let gate = &gate;
        let control = &control;
        let worker = scope.spawn(move || {
            let mut attempts = 0;
            let turn = acquire_source(gate, control, || {
                attempts += 1;
                admitted.send(attempts).unwrap();
                if attempts == 2 {
                    resumed.recv_timeout(timeout).unwrap();
                }
                Ok(true)
            })
            .unwrap();
            assert!(turn.is_some());
            assert_eq!(attempts, 2);
        });
        assert_eq!(ready.recv_timeout(timeout).unwrap(), 1);
        control.suspended.store(true, Ordering::Release);
        drop(first);
        assert_eq!(ready.recv_timeout(timeout).unwrap(), 2);
        let other = gate.acquire(&control.cancelled).unwrap().unwrap();
        drop(other);
        control.suspended.store(false, Ordering::Release);
        resume.send(()).unwrap();
        worker.join().unwrap();
    });
}
