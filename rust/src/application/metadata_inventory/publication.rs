use std::ops::ControlFlow;

use crate::domain::{
    LibraryChangeEnqueueReport, LibraryChangeIntent, MetadataInventoryComparisonUpdate,
    MetadataInventoryReport, MetadataInventoryRunStatus, ScanError,
};
use crate::ports::{
    LibraryChangeQueue, MetadataInventoryAbsencePublicationRequest, MetadataInventoryRepository,
};

use super::{InventoryExecution, checked_add};

pub(super) enum CandidatePage<'a> {
    Comparisons(&'a [MetadataInventoryComparisonUpdate]),
    Absences {
        expected_cursor: Option<&'a str>,
        next_cursor: &'a str,
        count: u64,
    },
}

impl CandidatePage<'_> {
    pub(super) fn publish(
        self,
        repository: &mut (impl MetadataInventoryRepository + LibraryChangeQueue),
        run_id: &str,
        execution: &InventoryExecution<'_>,
        intents: &[LibraryChangeIntent],
        report: &mut MetadataInventoryReport,
    ) -> Result<ControlFlow<()>, ScanError> {
        let observed = execution.observed_unix_ms;
        let policy = execution.queue_policy;
        let Some(authority) = execution.authority else {
            if !intents.is_empty() {
                let enqueue =
                    repository.enqueue_library_change_intents(intents, observed, policy)?;
                apply_enqueue_report(report, enqueue)?;
            }
            let run = match self {
                Self::Comparisons(updates) => {
                    repository.record_metadata_inventory_comparisons(run_id, updates, observed)?
                }
                Self::Absences {
                    expected_cursor,
                    next_cursor,
                    count,
                } => repository.advance_metadata_inventory_absence_cursor(
                    run_id,
                    expected_cursor,
                    next_cursor,
                    count,
                    observed,
                )?,
            };
            report.candidate_count = run.candidate_count;
            return Ok(ControlFlow::Continue(()));
        };

        // A recovery page must commit its queue entries, ownership and cursor together.
        let published = match self {
            Self::Comparisons(updates) => repository
                .publish_metadata_inventory_comparison_candidates(
                    authority, run_id, intents, updates, observed, policy,
                ),
            Self::Absences {
                expected_cursor,
                next_cursor,
                ..
            } => repository.publish_metadata_inventory_absence_candidates(
                authority,
                MetadataInventoryAbsencePublicationRequest {
                    run_id,
                    expected_cursor,
                    next_cursor,
                    intents,
                    updated_unix_ms: observed,
                    policy,
                },
            ),
        };
        match published {
            Ok(Some((enqueue, run))) => {
                apply_enqueue_report(report, enqueue)?;
                report.candidate_count = run.candidate_count;
                Ok(ControlFlow::Continue(()))
            }
            Ok(None) => {
                repository.terminate_metadata_inventory(
                    run_id,
                    MetadataInventoryRunStatus::Superseded,
                    None,
                    observed,
                )?;
                report.is_cancelled = true;
                Ok(ControlFlow::Break(()))
            }
            Err(error) if error.code == "metadata_inventory_backpressure" => {
                report.is_backpressured = true;
                Ok(ControlFlow::Break(()))
            }
            Err(error) => Err(error),
        }
    }
}

fn apply_enqueue_report(
    report: &mut MetadataInventoryReport,
    enqueue: LibraryChangeEnqueueReport,
) -> Result<(), ScanError> {
    report.enqueued_count = checked_add(
        report.enqueued_count,
        u64::from(enqueue.inserted_count),
        "metadata inventory enqueued count",
    )?;
    report.coalesced_count = checked_add(
        report.coalesced_count,
        u64::from(enqueue.coalesced_count),
        "metadata inventory coalesced count",
    )?;
    report.superseded_count = checked_add(
        report.superseded_count,
        u64::from(enqueue.superseded_count),
        "metadata inventory superseded count",
    )?;
    Ok(())
}
