use std::sync::Arc;

use crate::domain::classification_review::ClassificationReviewFilter;
use crate::domain::classification_selection::ClassificationReviewReason;
use crate::domain::{GalleryCollection, GalleryDuplicateMode, GalleryQuery};
use crate::ports::GalleryQueryRepository;
use crate::ports::classification_selection::ClassificationSelectionReader;

use super::*;

fn assert_review_reason(
    catalog: &SqliteCatalog,
    name: &str,
    expected: Option<ClassificationReviewReason>,
) {
    let target = selected(catalog, name);
    let items = catalog
        .classification_items(std::slice::from_ref(&target))
        .unwrap();
    assert_eq!(items[0].review_reason, expected);
}

#[test]
fn terminal_failure_and_retry_publish_coherent_card_status() {
    let (_directory, mut catalog) = fixture();
    let (run, session) = start(&mut catalog);
    verify(&mut catalog, "a", 'a');
    verify(&mut catalog, "c", 'a');
    request(
        &mut catalog,
        &session,
        &["a"],
        ClassificationWorkPriority::Requested,
    );
    let source = catalog
        .claim_classification_work(&session, 10)
        .unwrap()
        .unwrap();
    catalog.finish_classification_verification(&source).unwrap();
    let current_revision =
        |catalog: &SqliteCatalog| scalar(catalog, "SELECT revision FROM catalog_state") as u64;
    let revision = current_revision(&catalog);
    let library = GalleryQuery {
        duplicate_mode: GalleryDuplicateMode::Merged,
        ..Default::default()
    };
    let smart = GalleryQuery {
        collection: GalleryCollection::SmartAlbum {
            category_id: None,
            review: ClassificationReviewFilter::Pending,
        },
        ..library.clone()
    };
    let first = catalog
        .load_query_snapshot(1, &library, "library", None)
        .unwrap();
    catalog
        .load_query_snapshot(1, &smart, "pending", None)
        .unwrap();
    let cache = Arc::clone(&catalog.session.gallery_projections);
    let library_membership = cache.membership(&library, revision).unwrap();
    let smart_membership = cache.membership(&smart, revision).unwrap();
    for (attempt, now) in [10, 5_010, 35_010].into_iter().enumerate() {
        let claim = catalog
            .claim_classification_work(&session, now)
            .unwrap()
            .unwrap();
        catalog
            .fail_classification_work(
                &claim,
                &ClassificationWorkIssue {
                    kind: ClassificationWorkFailure::Transient,
                    code: "worker_failed".into(),
                    observed_unix_ms: now,
                },
            )
            .unwrap();
        let published = revision + u64::from(attempt == 2);
        assert_eq!(current_revision(&catalog), published);
        assert!(Arc::ptr_eq(
            &cache.membership(&library, published).unwrap(),
            &library_membership,
        ));
        if attempt == 2 {
            assert!(cache.membership(&smart, published).is_none());
        } else {
            assert!(Arc::ptr_eq(
                &cache.membership(&smart, published).unwrap(),
                &smart_membership,
            ));
        }
    }
    let revision = current_revision(&catalog);
    let refreshed = catalog
        .load_query_snapshot(1, &library, "library", None)
        .unwrap();
    assert_eq!(refreshed.snapshot.revision, revision);
    assert_eq!(refreshed.timeline.revision, revision);
    assert_eq!(refreshed.timeline.total_items, first.timeline.total_items);
    assert_eq!(
        refreshed.snapshot.assets[0].location_id,
        first.snapshot.assets[0].location_id,
    );
    let targets = [selected(&catalog, "a"), selected(&catalog, "c")];
    let failed = catalog
        .classification_annotations(revision, &targets)
        .unwrap();
    assert_eq!(failed.len(), 2);
    assert!(
        failed
            .iter()
            .all(|item| item.reason == ClassificationReviewReason::AnalysisFailed)
    );
    for name in ["a", "c"] {
        assert_review_reason(
            &catalog,
            name,
            Some(ClassificationReviewReason::AnalysisFailed),
        );
    }
    assert_eq!(catalog.retry_classification_work(&session, 20).unwrap(), 1);
    assert_eq!(current_revision(&catalog), revision + 1);
    assert!(
        catalog
            .classification_annotations(revision + 1, &targets)
            .unwrap()
            .is_empty()
    );
    assert_review_reason(&catalog, "c", None);
    let claim = catalog
        .claim_classification_work(&session, 20)
        .unwrap()
        .unwrap();
    catalog
        .publish_classification_work(&claim, &evidence(&run, &claim))
        .unwrap();
    assert!(
        catalog
            .classification_annotations(current_revision(&catalog), &targets)
            .unwrap()
            .iter()
            .all(|item| item.reason == ClassificationReviewReason::Uncalibrated)
    );
    assert_review_reason(
        &catalog,
        "c",
        Some(ClassificationReviewReason::Uncalibrated),
    );
}

#[test]
fn failed_source_does_not_override_a_human_classification() {
    let (_directory, mut catalog) = fixture();
    let (_, session) = start(&mut catalog);
    request(
        &mut catalog,
        &session,
        &["b"],
        ClassificationWorkPriority::Requested,
    );
    let claim = catalog
        .claim_classification_work(&session, 10)
        .unwrap()
        .unwrap();
    catalog
        .fail_classification_work(
            &claim,
            &ClassificationWorkIssue {
                kind: ClassificationWorkFailure::Permanent,
                code: "corrupt_image".into(),
                observed_unix_ms: 20,
            },
        )
        .unwrap();
    let target = selected(&catalog, "b");
    let revision = scalar(&catalog, "SELECT revision FROM catalog_state") as u64;
    assert_eq!(
        catalog
            .classification_annotations(revision, std::slice::from_ref(&target))
            .unwrap()[0]
            .reason,
        ClassificationReviewReason::AnalysisFailed
    );
    assert_review_reason(
        &catalog,
        "b",
        Some(ClassificationReviewReason::AnalysisFailed),
    );
    let prepared = prepare(&catalog, &["b"]);
    catalog
        .change_classification(
            &id("human"),
            &prepared,
            &ClassificationAction::Correct(category("photo")),
        )
        .unwrap();
    let revision = scalar(&catalog, "SELECT revision FROM catalog_state") as u64;
    assert!(
        catalog
            .classification_annotations(revision, &[target])
            .unwrap()
            .is_empty()
    );
    assert_review_reason(&catalog, "b", None);
}
