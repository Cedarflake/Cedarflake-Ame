use std::time::Duration;

use super::*;
use crate::domain::organization::OrganizationSelection;
use crate::ports::semantic_catalog::SemanticCandidate;

fn candidate(id: &str) -> SemanticCandidate {
    SemanticCandidate {
        source: OrganizationSelection {
            location_id: id.into(),
            asset_id: format!("asset-{id}"),
            source_generation: 1,
        },
        content: None,
    }
}

fn timeout() -> ScanError {
    ScanError::new("classification_worker_timeout", "The worker timed out")
}

fn ready(batch: &mut IndexBatch, now_ms: u64) -> &str {
    match batch.next(now_ms) {
        NextSource::Ready(candidate) => &candidate.source.location_id,
        _ => panic!("expected a photo ready for indexing"),
    }
}

#[test]
fn a_due_retry_precedes_the_remaining_page_without_moving_the_catalog_cursor() {
    let mut batch = IndexBatch::default();
    batch.admit(1, vec![candidate("a"), candidate("b"), candidate("c")]);
    assert_eq!(ready(&mut batch, 100), "a");
    batch.failed(timeout(), 100).unwrap();
    assert_eq!(ready(&mut batch, 101), "b");
    // A deadline does not displace a foreground-interrupted source.
    assert_eq!(ready(&mut batch, 5_100), "b");
    batch.complete();
    assert_eq!(ready(&mut batch, 5_100), "a");
    batch.complete();
    assert!(batch.issue().is_none());
    assert_eq!(ready(&mut batch, 5_101), "c");
    batch.complete();
    assert!(batch.is_empty());
    assert_eq!(batch.after(), "c");
}

#[test]
fn repeated_timeouts_stop_and_device_failure_keeps_the_current_photo() {
    let mut batch = IndexBatch::default();
    batch.admit(1, vec![candidate("a"), candidate("b")]);
    assert_eq!(ready(&mut batch, 0), "a");
    let code = crate::domain::classification_acceleration::GPU_UNAVAILABLE;
    assert_eq!(
        batch
            .failed(ScanError::new(code, "GPU lost"), 0)
            .unwrap_err()
            .code,
        code
    );
    assert_eq!(ready(&mut batch, 0), "a");
    batch.failed(timeout(), 0).unwrap();
    assert_eq!(ready(&mut batch, 1), "b");
    batch
        .failed(
            ScanError::new("classification_image_decode_failed", "Bad image"),
            1,
        )
        .unwrap();
    assert!(
        matches!(batch.next(4_999), NextSource::Wait(delay) if delay == Duration::from_millis(1))
    );
    assert_eq!(ready(&mut batch, 5_000), "a");
    batch.failed(timeout(), 5_000).unwrap();
    assert!(
        matches!(batch.next(5_001), NextSource::Wait(delay) if delay == Duration::from_millis(29_999))
    );
    assert_eq!(ready(&mut batch, 35_000), "a");
    batch.failed(timeout(), 35_000).unwrap();
    assert!(matches!(batch.next(u64::MAX), NextSource::Drained));
    assert_eq!(batch.issue(), Some("classification_worker_timeout"));
}

#[test]
fn a_catalog_change_during_a_pass_requires_a_sweep_behind_the_cursor() {
    let mut pass = SemanticIndexPass::default();
    pass.batch.admit(11, vec![candidate("b")]);
    assert_eq!(ready(&mut pass.batch, 0), "b");
    pass.batch.complete();
    pass.batch.admit(12, vec![candidate("c")]);
    assert_eq!(ready(&mut pass.batch, 1), "c");
    pass.batch.complete();
    assert_eq!(pass.finish_pass(12), Step::Progress);
    assert_eq!(pass.completed_revision, Some(11));
    assert!(pass.status.indexing);

    let mut caught_up = SemanticIndexPass::default();
    assert_eq!(
        caught_up.finish_pass(12),
        Step::Waiting { wake_after: None }
    );
    assert_eq!(caught_up.completed_revision, Some(12));
    assert!(!caught_up.status.indexing);
}
