use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::domain::GalleryDuplicateMode;

use super::*;

fn library() -> GalleryQuery {
    GalleryQuery {
        duplicate_mode: GalleryDuplicateMode::Merged,
        sort_key: GallerySortKey::FileName,
        sort_direction: GallerySortDirection::Ascending,
        ..Default::default()
    }
}

#[test]
fn committed_run_and_prediction_reuse_library_membership_with_fresh_snapshot_authority() {
    let (_directory, mut catalog) = fixture();
    publish_group(&mut catalog, &["a", "c"], 'a');
    publish_group(&mut catalog, &["b"], 'b');
    let run = setup(&mut catalog);
    let query = library();
    let first = catalog
        .load_query_snapshot(1, &query, "library", None)
        .unwrap();
    let cache = Arc::clone(&catalog.session.gallery_projections);
    let retained = cache.membership(&query, first.snapshot.revision).unwrap();
    let replacement = ClassificationRun::new(
        id("replacement-run"),
        run.model(),
        run.primary_rules(),
        None,
    )
    .unwrap();

    catalog
        .begin_classification_run(&replacement, None)
        .unwrap();
    let after_begin = first.snapshot.revision + 1;
    assert!(Arc::ptr_eq(
        &cache.membership(&query, after_begin).unwrap(),
        &retained,
    ));
    let smart = super::super::query(Some("drawing"), ClassificationReviewFilter::All);
    assert_eq!(
        catalog
            .load_query_snapshot(1, &smart, "drawing", None)
            .unwrap()
            .timeline
            .total_items,
        0,
    );

    let prediction = predict(&mut catalog, &replacement, "a", "drawing-a", "drawing");
    let revision = after_begin + 1;
    assert!(Arc::ptr_eq(
        &cache.membership(&query, revision).unwrap(),
        &retained,
    ));
    assert!(cache.membership(&smart, revision).is_none());
    let current = catalog
        .load_query_snapshot(1, &query, "library", None)
        .unwrap();
    assert_eq!(current.snapshot.revision, revision);
    assert_eq!(current.timeline.revision, revision);
    assert_eq!(current.timeline.total_items, 2);
    assert_eq!(current.timeline.total_source_items, 3);
    assert_eq!(current.snapshot.assets[0].location_id, "a");
    assert_eq!(
        catalog
            .load_snapshot(
                1,
                &query,
                "library",
                first.snapshot.next_cursor.as_ref(),
                None,
                None,
            )
            .unwrap_err()
            .code,
        "catalog_cursor_stale",
    );
    let next = catalog
        .load_snapshot(
            1,
            &query,
            "library",
            current.snapshot.next_cursor.as_ref(),
            None,
            None,
        )
        .unwrap();
    assert_eq!(next.revision, revision);
    assert_eq!(next.assets[0].location_id, "b");
    assert_eq!(
        catalog
            .load_query_snapshot(1, &smart, "drawing", None)
            .unwrap()
            .timeline
            .total_items,
        1,
    );
    assert!(
        !catalog
            .publish_classification_prediction(&selected(&catalog, "a"), &prediction)
            .unwrap()
    );
    assert!(Arc::ptr_eq(
        &cache.membership(&query, revision).unwrap(),
        &retained,
    ));
}

#[test]
fn rejected_classification_commits_do_not_grant_projection_reuse() {
    for operation in ["begin", "prediction"] {
        let (_directory, mut catalog) = fixture();
        publish_group(&mut catalog, &["a"], 'a');
        let run = setup(&mut catalog);
        let previous = predict(&mut catalog, &run, "a", "previous", "drawing");
        let query = library();
        let snapshot = catalog
            .load_query_snapshot(1, &query, "library", None)
            .unwrap();
        let revision = snapshot.snapshot.revision;
        let cache = Arc::clone(&catalog.session.gallery_projections);
        let retained = cache.membership(&query, revision).unwrap();
        let observed = Arc::new(AtomicBool::new(false));
        let hook_observed = Arc::clone(&observed);
        let hook_cache = Arc::clone(&cache);
        let hook_query = query.clone();
        catalog
            .connection
            .commit_hook(Some(move || {
                hook_observed.store(
                    hook_cache.membership(&hook_query, revision).is_some()
                        && hook_cache.membership(&hook_query, revision + 1).is_none(),
                    Ordering::SeqCst,
                );
                true
            }))
            .unwrap();

        let result = if operation == "begin" {
            let replacement =
                ClassificationRun::new(id("rejected-run"), run.model(), run.primary_rules(), None)
                    .unwrap();
            catalog.begin_classification_run(&replacement, None)
        } else {
            let prediction = PredictionEvidence::new(
                id("rejected-prediction"),
                run.clone(),
                previous.content().clone(),
                RankedPrediction::new(
                    run.primary_rules(),
                    run.model(),
                    [
                        CategoryScore {
                            category_id: category("drawing"),
                            similarity: 0.2,
                        },
                        CategoryScore {
                            category_id: category("photo"),
                            similarity: 0.8,
                        },
                    ]
                    .into(),
                )
                .unwrap(),
                None,
                ReviewRecommendation::Uncalibrated,
            )
            .unwrap();
            catalog
                .publish_classification_prediction(&selected(&catalog, "a"), &prediction)
                .map(|_| ())
        };
        catalog
            .connection
            .commit_hook(None::<fn() -> bool>)
            .unwrap();

        assert!(result.is_err(), "{operation}");
        assert!(observed.load(Ordering::SeqCst), "{operation}");
        assert_eq!(
            scalar(&catalog, "SELECT revision FROM catalog_state"),
            revision as i64
        );
        assert_eq!(
            scalar(&catalog, "SELECT COUNT(*) FROM classification_predictions"),
            1
        );
        assert_eq!(
            scalar(&catalog, "SELECT COUNT(*) FROM classification_runs"),
            1
        );
        assert!(Arc::ptr_eq(
            &cache.membership(&query, revision).unwrap(),
            &retained,
        ));
        assert!(cache.membership(&query, revision + 1).is_none());
    }
}

#[test]
fn an_independent_catalog_publication_leaves_a_gap_in_local_reuse_proof() {
    let (directory, mut catalog) = fixture();
    publish_group(&mut catalog, &["a"], 'a');
    publish_group(&mut catalog, &["b"], 'b');
    let run = setup(&mut catalog);
    let query = library();
    let previous = catalog
        .load_query_snapshot(1, &query, "library", None)
        .unwrap();
    let cache = Arc::clone(&catalog.session.gallery_projections);
    let retained = cache
        .membership(&query, previous.snapshot.revision)
        .unwrap();
    let mut independent = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    predict(&mut independent, &run, "a", "independent-a", "drawing");
    predict(&mut catalog, &run, "b", "local-b", "drawing");

    let revision = previous.snapshot.revision + 2;
    assert!(cache.membership(&query, revision).is_none());
    assert!(
        cache
            .membership(&query, previous.snapshot.revision)
            .is_none()
    );
    let current = catalog
        .load_query_snapshot(1, &query, "library", None)
        .unwrap();
    assert_eq!(current.snapshot.revision, revision);
    assert!(!Arc::ptr_eq(
        &cache.membership(&query, revision).unwrap(),
        &retained,
    ));
    assert_eq!(current.timeline.total_items, previous.timeline.total_items);
}
