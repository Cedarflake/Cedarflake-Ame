use super::*;
use crate::domain::classification::work::{ClassificationWorkPriority, ClassificationWorkTarget};

#[test]
fn stable_selection_survives_reopen_and_does_not_replace_analysis_evidence() {
    let (directory, mut catalog) = fixture();
    publish_group(&mut catalog, &["a"], 'a');
    let mut change = request(
        &catalog,
        "start",
        taxonomy(),
        ClassificationConfigurationAction::Enable,
    );
    let rules = change.setup.primary().clone();
    let model = crate::domain::classification::label_stability::tests::model();
    change.setup = ClassificationAnalysisSetup::new(
        ClassificationRun::new(id("start"), model, rules.revision(), None).unwrap(),
        rules,
        None,
    )
    .unwrap();
    catalog.save_classification_configuration(&change).unwrap();
    assert!(publish_prediction(
        &mut catalog,
        &change.setup,
        "a",
        "first",
        "drawing"
    ));
    let observed = prepare(&catalog, &["a"]);
    let ClassificationSubject::Exact(content) = &observed.groups[0].target.subject else {
        panic!("Expected content")
    };
    for (index, photo_score, expected, revision_delta) in [
        (0, 0.203, "drawing", 0),
        (1, 0.21, "photo", 1),
        (2, 0.197, "photo", 0),
        (3, 0.19, "drawing", 1),
    ] {
        let revision = scalar(&catalog, "SELECT revision FROM catalog_state");
        let evidence = PredictionEvidence::new(
            id(&format!("next-{index}")),
            change.setup.run().clone(),
            content.clone(),
            RankedPrediction::new(
                change.setup.primary().revision(),
                model,
                change
                    .setup
                    .primary()
                    .categories()
                    .iter()
                    .map(|definition| CategoryScore {
                        category_id: definition.id().clone(),
                        similarity: if definition.id().as_str() == "photo" {
                            photo_score
                        } else {
                            0.2
                        },
                    })
                    .collect(),
            )
            .unwrap(),
            None,
            ReviewRecommendation::Uncalibrated,
        )
        .unwrap();
        assert!(
            catalog
                .publish_classification_prediction(&selected(&catalog, "a"), &evidence)
                .unwrap()
        );
        assert_eq!(
            scalar(&catalog, "SELECT revision FROM catalog_state"),
            revision + revision_delta
        );
        assert_eq!(
            scalar(&catalog, "SELECT COUNT(*) FROM classification_predictions"),
            index + 2
        );
        assert_eq!(members(&mut catalog, expected), ["a"]);
        let other = if expected == "drawing" {
            "photo"
        } else {
            "drawing"
        };
        assert!(members(&mut catalog, other).is_empty());
        assert_eq!(
            displayed(&catalog, "a").category_id.as_deref(),
            Some(expected)
        );
        drop(catalog);
        catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
        assert_eq!(
            scalar(&catalog, "SELECT revision FROM catalog_state"),
            revision + revision_delta
        );
        assert_eq!(
            displayed(&catalog, "a").category_id.as_deref(),
            Some(expected)
        );
    }
    assert_eq!(
        scalar(&catalog, "SELECT COUNT(*) FROM classification_predictions"),
        5
    );
}

#[test]
fn restoring_rules_readmits_cached_evidence_without_another_analysis() {
    let (directory, mut catalog) = fixture();
    publish_group(&mut catalog, &["a"], 'a');
    let initial = start(&mut catalog, taxonomy());
    let original = initial.primary().categories()[0].clone();
    assert!(publish_prediction(
        &mut catalog,
        &initial,
        "a",
        "initial",
        "drawing"
    ));
    let dispatch = catalog.classification_dispatch_state().unwrap();
    let session = id("cache-session");
    catalog
        .open_classification_session(dispatch.revision, &session)
        .unwrap();
    consume_cached_source(&mut catalog, &session);
    replace_description(&mut catalog, "changed-description");
    let changed = current_setup(&catalog);
    assert!(publish_prediction(
        &mut catalog,
        &changed,
        "a",
        "changed",
        "photo"
    ));
    assert_eq!(
        displayed(&catalog, "a").category_id.as_deref(),
        Some("photo")
    );
    let restore = edit(
        &catalog,
        "restore-description",
        Some(changed.primary().categories()[0].clone()),
        Some(original),
    );
    catalog.save_classification_term(&restore).unwrap();
    consume_cached_source(&mut catalog, &session);
    assert_eq!(
        displayed(&catalog, "a").category_id.as_deref(),
        Some("drawing")
    );
    assert_eq!(
        scalar(&catalog, "SELECT COUNT(*) FROM classification_predictions"),
        2
    );
    drop(catalog);
    catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    assert_eq!(
        displayed(&catalog, "a").category_id.as_deref(),
        Some("drawing")
    );
    assert_eq!(
        catalog
            .request_classification_sources(
                &session,
                &[selected(&catalog, "a")],
                ClassificationWorkPriority::Requested,
                10
            )
            .unwrap(),
        0
    );
    assert!(
        catalog
            .claim_classification_work(&session, 10)
            .unwrap()
            .is_none()
    );
}

fn consume_cached_source(catalog: &mut SqliteCatalog, session: &ClassificationRecordId) {
    catalog
        .request_classification_sources(
            session,
            &[selected(catalog, "a")],
            ClassificationWorkPriority::Requested,
            10,
        )
        .unwrap();
    let lease = catalog
        .claim_classification_work(session, 10)
        .unwrap()
        .unwrap();
    assert!(matches!(
        lease.target,
        ClassificationWorkTarget::VerifySource(_)
    ));
    assert!(catalog.finish_classification_verification(&lease).unwrap());
    assert!(
        catalog
            .claim_classification_work(session, 10)
            .unwrap()
            .is_none()
    );
}
