use super::executor::execution_error;
use super::*;
use crate::application::classification_dispatch::MonotonicDispatchClock;
use crate::application::semantic_requests::SearchRequests;
use crate::domain::classification::work::ClassificationWorkFailure;
use crate::domain::semantic_results::SemanticSearchInput;
use crate::ports::classification_execution::ClassificationExecutionError;

#[test]
fn automatic_maintenance_keeps_the_last_reply_but_shutdown_still_cancels() {
    let signals = ClassificationDispatchSignals::new(MonotonicDispatchClock::default());
    let submit = |queue: &SearchRequests| {
        queue.submit(
            &signals,
            Default::default(),
            SemanticSearchInput::Text {
                description: "mountains".into(),
            },
        )
    };
    let queue = SearchRequests::default();
    let ticket = submit(&queue).unwrap();
    let active = queue.take().unwrap().unwrap();
    queue.drain_for_maintenance().unwrap();
    active.complete(Err(ScanError::new("reply", "delivered")));
    assert!(queue.take().unwrap().is_none());
    queue.finish_worker();
    assert_eq!(ticket.wait().unwrap_err().code, "reply");
    assert!(matches!(submit(&queue), Err(error) if error.code == "semantic_maintenance_pending"));

    let queue = SearchRequests::default();
    let obsolete = submit(&queue).unwrap();
    let active = queue.take().unwrap().unwrap();
    queue.drain_for_maintenance().unwrap();
    let pending = submit(&queue).unwrap();
    active.complete(Err(ScanError::new("obsolete", "superseded")));
    assert_eq!(obsolete.wait().unwrap_err().code, "semantic_cancelled");
    let latest = queue.take().unwrap().unwrap();
    queue.close();
    latest.complete(Err(ScanError::new("late", "already closed")));
    assert_eq!(pending.wait().unwrap_err().code, "semantic_cancelled");
    assert!(matches!(submit(&queue), Err(error) if error.code == "semantic_session_unavailable"));
}

#[test]
fn device_recovery_keeps_the_original_reply_and_never_revives_a_replaced_search() {
    let signals = ClassificationDispatchSignals::new(MonotonicDispatchClock::default());
    let queue = SearchRequests::default();
    let submit = |text: &str| {
        queue
            .submit(
                &signals,
                Default::default(),
                SemanticSearchInput::Text {
                    description: text.into(),
                },
            )
            .unwrap()
    };
    let ticket = submit("first");
    let interrupted = queue.take().unwrap().unwrap();
    queue.drain_for_maintenance().unwrap();
    queue.suspend_for_device_change(Some(interrupted)).unwrap();
    queue.finish_worker();
    assert!(!queue.is_closed().unwrap());
    assert!(queue.take().unwrap().is_none());
    queue.resume_after_device_change().unwrap();
    queue
        .take()
        .unwrap()
        .unwrap()
        .complete(Err(ScanError::new("reply", "resumed")));
    assert_eq!(ticket.wait().unwrap_err().code, "reply");

    let old = submit("old");
    let interrupted = queue.take().unwrap().unwrap();
    let latest = submit("latest");
    queue.suspend_for_device_change(Some(interrupted)).unwrap();
    queue.resume_after_device_change().unwrap();
    let resumed = queue.take().unwrap().unwrap();
    assert!(
        matches!(&resumed.input, SemanticSearchInput::Text { description } if description == "latest")
    );
    assert!(old.wait().is_err());
    queue.suspend_for_device_change(Some(resumed)).unwrap();
    latest.cancel();
    queue.resume_after_device_change().unwrap();
    assert!(queue.take().unwrap().is_none());
    queue.finish_worker();
    assert!(queue.is_closed().unwrap());
}

#[test]
fn changed_or_unavailable_sources_wait_without_exhausting_model_retries() {
    for code in [
        "viewer_source_guard_failed",
        "source_became_unavailable",
        "source_changed_during_scan",
        "source_replaced_during_scan",
        "source_revision_changed_during_scan",
        "source_identity_unavailable",
        "source_revision_unavailable",
        "source_revalidation_failed",
        "classification_source_read_failed",
    ] {
        assert!(matches!(
            execution_error(ScanError::new(code, "Source is unavailable")),
            ClassificationExecutionError::Work {
                kind: ClassificationWorkFailure::Unavailable,
                ..
            }
        ));
    }
}

#[test]
fn model_setup_and_unknown_failures_stop_the_run_without_classifying_images_as_bad() {
    for code in [
        "classification_artifact_rejected",
        "classification_runtime_unavailable",
        "unexpected_failure",
    ] {
        match execution_error(ScanError::new(code, "Preparation failed")) {
            ClassificationExecutionError::Blocked(error) => assert_eq!(error.code, code),
            _ => panic!("a setup failure must retain its run-level outcome"),
        }
    }
    assert!(matches!(
        execution_error(ScanError::new(
            "classification_worker_exited",
            "Worker exited"
        )),
        ClassificationExecutionError::Work {
            kind: ClassificationWorkFailure::Transient,
            ..
        }
    ));
    assert!(matches!(
        execution_error(ScanError::new(
            "classification_image_decode_failed",
            "Image is invalid"
        )),
        ClassificationExecutionError::Work {
            kind: ClassificationWorkFailure::Permanent,
            ..
        }
    ));
}
