use crate::domain::{
    IncrementalLibraryChangeReport, LeasedLibraryChange, LibraryChangeLeaseIdentity,
    LibraryChangeLeaseUpdateOutcome, LibraryChangeQueuePolicy, ScanError,
};
use crate::ports::LibraryChangeQueue;

use super::{PreparedChange, count_overflow};

pub(super) fn defer_cancelled_leases(
    repository: &mut impl LibraryChangeQueue,
    leased: &[LeasedLibraryChange],
    now_unix_ms: i64,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    let identities = leased
        .iter()
        .map(LibraryChangeLeaseIdentity::from)
        .collect::<Vec<_>>();
    return_leases(repository, &identities, now_unix_ms, now_unix_ms, report)
}

pub(super) fn defer_leased_change(
    repository: &mut impl LibraryChangeQueue,
    leased: &LeasedLibraryChange,
    now_unix_ms: i64,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    defer_cancelled_leases(
        repository,
        std::slice::from_ref(leased),
        now_unix_ms,
        report,
    )
}

pub(super) fn defer_changes(
    repository: &mut impl LibraryChangeQueue,
    changes: &[PreparedChange],
    now_unix_ms: i64,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    return_leases(
        repository,
        &prepared_leases(changes),
        now_unix_ms,
        now_unix_ms,
        report,
    )
}

pub(super) fn defer_contended_publication(
    repository: &mut impl LibraryChangeQueue,
    changes: &[PreparedChange],
    now_unix_ms: i64,
    policy: LibraryChangeQueuePolicy,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    // The next lease must rediscover membership and prepare new mutations. Delay
    // this batch so other work can run even during continuous catalog publication.
    let delay = i64::try_from(policy.retry_initial_delay_millis).unwrap_or(i64::MAX);
    return_leases(
        repository,
        &prepared_leases(changes),
        now_unix_ms,
        now_unix_ms.saturating_add(delay),
        report,
    )
}

fn prepared_leases(changes: &[PreparedChange]) -> Vec<LibraryChangeLeaseIdentity> {
    changes
        .iter()
        .map(|change| LibraryChangeLeaseIdentity {
            change_id: change.completion.change_id,
            lease_generation: change.completion.lease_generation,
        })
        .collect()
}

fn return_leases(
    repository: &mut impl LibraryChangeQueue,
    identities: &[LibraryChangeLeaseIdentity],
    now_unix_ms: i64,
    ready_unix_ms: i64,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    let outcomes =
        repository.defer_library_changes_until(identities, now_unix_ms, ready_unix_ms)?;
    if outcomes.len() != identities.len() {
        return Err(ScanError::new(
            "change_queue_deferral_outcome_invalid",
            "The queue must return exactly one outcome for each deferred lease",
        ));
    }
    for outcome in outcomes {
        record_lease_deferral(outcome, report)?;
    }
    Ok(())
}

fn record_lease_deferral(
    outcome: LibraryChangeLeaseUpdateOutcome,
    report: &mut IncrementalLibraryChangeReport,
) -> Result<(), ScanError> {
    match outcome {
        LibraryChangeLeaseUpdateOutcome::Applied => {
            report.deferred_count = report
                .deferred_count
                .checked_add(1)
                .ok_or_else(|| count_overflow("deferred change count"))?;
        }
        LibraryChangeLeaseUpdateOutcome::Superseded
        | LibraryChangeLeaseUpdateOutcome::LeaseMismatch
        | LibraryChangeLeaseUpdateOutcome::Missing => {
            report.superseded_count = report
                .superseded_count
                .checked_add(1)
                .ok_or_else(|| count_overflow("superseded change count"))?;
        }
    }
    Ok(())
}
