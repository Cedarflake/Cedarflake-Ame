use super::{Signals, production, scheduling::ImageTurn};
use crate::domain::ScanError;
use crate::domain::photo_index::{IndexPolicy, PhotoIndexKind, PhotoIndexStage, PhotoObservation};
use crate::ports::photo_index::{PhotoAnalyzer, PhotoIndexStore};
use std::sync::atomic::Ordering;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

pub(super) fn run(
    kind: PhotoIndexKind,
    activation: crate::domain::photo_index::PhotoIndexActivation,
    retry: bool,
    signals: &Signals,
) -> Result<PhotoIndexStage, ScanError> {
    use crate::domain::photo_index::PhotoIndexActivation;
    let enable = activation != PhotoIndexActivation::Resume;
    let download = activation == PhotoIndexActivation::DownloadAndEnable;
    let mut db = super::store()?;
    let policy = production::policy(kind)?;
    if !enable && !db.index_enabled(policy)? {
        return Ok(PhotoIndexStage::Cancelled);
    }
    if retry {
        db.retry_skipped(kind)?;
    }
    signals.wait_for_idle()?;
    let counts = db.index_counts(kind)?;
    let pending = counts.completed + counts.skipped < counts.total;
    signals.update(|value| *value = counts);
    let mut analyzer = production::analyzer(policy)?;
    if pending || enable {
        analyzer.ensure_ready(download, &signals.cancel, &mut |done, total| {
            signals.update(|p| {
                p.stage = PhotoIndexStage::Downloading;
                p.downloaded_bytes = done;
                p.package_bytes = total;
            });
        })?;
    }
    if signals.cancel.load(Ordering::Acquire) {
        return Ok(PhotoIndexStage::Cancelled);
    }
    if enable {
        db.set_index_enabled(kind, true, false)?;
    }
    if pending {
        if !production::has_capacity() {
            return Ok(PhotoIndexStage::Waiting);
        }
        let run = format!(
            "{}-{}",
            std::process::id(),
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_nanos()
        );
        signals.update(|p| p.stage = PhotoIndexStage::Reading);
        let mut capacity_check = Instant::now();
        for priority in [true, false] {
            if priority && kind != PhotoIndexKind::Text {
                continue;
            }
            let mut after = 0;
            loop {
                signals.wait_for_idle()?;
                let page = db.index_page(kind, priority, after)?;
                if page.is_empty() {
                    break;
                }
                for row in page {
                    signals.wait_for_idle()?;
                    if capacity_check.elapsed() >= Duration::from_secs(2) {
                        if !production::has_capacity() {
                            return Ok(PhotoIndexStage::Waiting);
                        }
                        capacity_check = Instant::now();
                    }
                    let requested = signals
                        .priority
                        .lock()
                        .unwrap_or_else(|e| e.into_inner())
                        .take();
                    if let Some(requested) = requested
                        && requested != row.location_id
                    {
                        process(&mut db, &mut analyzer, policy, &run, &requested, signals)?;
                    }
                    process(
                        &mut db,
                        &mut analyzer,
                        policy,
                        &run,
                        &row.location_id,
                        signals,
                    )?;
                    after = row.position;
                }
            }
        }
    }
    drop(analyzer);
    signals.wait_for_idle()?;
    while db.discard_retired(kind)? == 256 {
        signals.wait_for_idle()?;
    }
    signals.wait_for_idle()?;
    let latest = db.index_counts(kind)?;
    signals.update(|value| *value = latest);
    Ok(PhotoIndexStage::Finished)
}

fn process(
    db: &mut impl PhotoIndexStore,
    engine: &mut impl PhotoAnalyzer,
    policy: IndexPolicy,
    run: &str,
    id: &str,
    signals: &Signals,
) -> Result<(), ScanError> {
    let kind = policy.kind;
    let (candidate, mut result) = loop {
        signals.wait_for_idle()?;
        let Some(candidate) = db.index_candidate(kind, id)? else {
            return Ok(());
        };
        let Some(_turn) = ImageTurn::for_index(signals)? else {
            continue;
        };
        let result = engine.analyze(&candidate, &signals.cancel);
        break (candidate, result);
    };
    signals.check()?;
    if let Err(error) = &result
        && error.code == "photo_index_worker_failed"
    {
        return Err(error.clone());
    }
    if let Ok(PhotoObservation::People(faces)) = &mut result {
        super::people::assign(db, faces, &signals.cancel)?;
        signals.check()?;
    }
    // Reopen only for publication. A large inference never holds a source writer out.
    let proof = result
        .as_ref()
        .ok()
        .map(|_| engine.revalidate(&candidate))
        .transpose();
    let observation = match &proof {
        Ok(_) => result.as_ref().map_err(|error| error.code.as_str()),
        Err(error) => Err(error.code.as_str()),
    };
    if let Some(id) = db.record_observation(policy, run, &candidate.location, observation)? {
        signals.update(|p| {
            p.cursor = p.cursor.max(id);
            if observation.is_ok() {
                p.completed += 1;
                if let Ok(PhotoObservation::Quality(reading)) = observation {
                    p.quality_counts.get_or_insert_default().include(reading);
                }
            } else {
                p.skipped += 1;
            }
        });
    }
    Ok(())
}
