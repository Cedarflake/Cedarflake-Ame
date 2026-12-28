use std::sync::mpsc::{SyncSender, sync_channel};
use std::thread;

use super::{PredictionRun, ScanError, StoredPrediction};

const SERIAL_PREFIX: usize = 512;
const MAX_WORKERS: usize = 3;
const BATCH_BYTES: usize = 256 * 1024;
const BATCH_ROWS: usize = 128;

type Batch = Vec<StoredPrediction>;

pub(super) fn validate(
    run: &PredictionRun,
    mut rows: impl Iterator<Item = Result<StoredPrediction, ScanError>>,
) -> Result<(), ScanError> {
    // Do not create threads for a short history or frequently changing runs.
    for _ in 0..SERIAL_PREFIX {
        let Some(row) = rows.next() else {
            return Ok(());
        };
        run.validate(&row?)?;
    }

    // Only this thread owns the SQLite snapshot. All readers of this immutable
    // rule set finish before a different run can replace it.
    let capacity = thread::available_parallelism()
        .map_or(0, |count| count.get().saturating_sub(1).min(MAX_WORKERS));
    thread::scope(|scope| {
        let mut workers = Vec::new();
        let mut senders = Vec::new();
        for _ in 0..capacity {
            let (sender, incoming) = sync_channel::<Batch>(1);
            let worker = thread::Builder::new().spawn_scoped(scope, move || {
                for row in incoming.into_iter().flatten() {
                    run.validate(&row)?;
                }
                Ok(())
            });
            let Ok(worker) = worker else { break };
            senders.push(sender);
            workers.push(worker);
        }
        let mut result = dispatch(run, rows, &senders);
        drop(senders);
        for worker in workers {
            let checked = worker.join().unwrap_or_else(|_| Err(interrupted()));
            result = checked.and(result);
        }
        result
    })
}

fn dispatch(
    run: &PredictionRun,
    rows: impl Iterator<Item = Result<StoredPrediction, ScanError>>,
    senders: &[SyncSender<Batch>],
) -> Result<(), ScanError> {
    let mut batch = Vec::with_capacity(BATCH_ROWS);
    let mut bytes = 0;
    let mut next = 0;
    for row in rows {
        let row = row?;
        let size = row.size();
        if senders.is_empty() || size > BATCH_BYTES {
            run.validate(&row)?;
            continue;
        }
        if batch.len() == BATCH_ROWS || bytes + size > BATCH_BYTES {
            senders[next].send(batch).map_err(|_| interrupted())?;
            next = (next + 1) % senders.len();
            batch = Vec::with_capacity(BATCH_ROWS);
            bytes = 0;
        }
        batch.push(row);
        bytes += size;
    }
    for row in batch {
        run.validate(&row)?;
    }
    Ok(())
}

fn interrupted() -> ScanError {
    ScanError::new(
        "catalog_validation_interrupted",
        "Classification validation did not finish",
    )
}
