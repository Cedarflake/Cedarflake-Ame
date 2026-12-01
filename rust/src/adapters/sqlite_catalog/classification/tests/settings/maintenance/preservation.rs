use std::sync::{Arc, atomic::Ordering};

use crate::domain::classification::ClassificationSubject;
use crate::ports::exact_duplicates::ExactDuplicateRepository;

use super::*;

fn publish_prediction(
    catalog: &mut SqliteCatalog,
    setup: &ClassificationAnalysisSetup,
    image: &str,
    prediction_id: &str,
    winner: &str,
) -> bool {
    let observed = prepare(catalog, &[image]);
    let ClassificationSubject::Exact(content) = &observed.groups[0].target.subject else {
        panic!("Expected verified fixture content");
    };
    let ranking = RankedPrediction::new(
        setup.primary().revision(),
        setup.run().model(),
        setup
            .primary()
            .categories()
            .iter()
            .map(|definition| CategoryScore {
                category_id: definition.id().clone(),
                similarity: if definition.id().as_str() == winner {
                    0.8
                } else {
                    0.2
                },
            })
            .collect(),
    )
    .unwrap();
    let evidence = PredictionEvidence::new(
        id(prediction_id),
        setup.run().clone(),
        content.clone(),
        ranking,
        None,
        ReviewRecommendation::Uncalibrated,
    )
    .unwrap();
    catalog
        .publish_classification_prediction(&selected(catalog, image), &evidence)
        .unwrap()
}

#[test]
fn category_addition_retains_display_until_rematching_without_old_prediction_authority() {
    let (directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let initial = catalog
        .load_classification_setup(&id("start"))
        .unwrap()
        .unwrap();
    for image in ["a", "b"] {
        assert!(publish_prediction(
            &mut catalog,
            &initial,
            image,
            &format!("initial-{image}"),
            "drawing"
        ));
    }
    let old_selection = prepare(&catalog, &["a"]);
    let plan = plan(&catalog, &evidence(&catalog));
    catalog
        .apply_category_expansion(&plan, &Arc::new(AtomicBool::new(false)))
        .unwrap();
    drop(catalog);
    let mut catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    let selections = [selected(&catalog, "a"), selected(&catalog, "b")];
    for item in catalog.classification_items(&selections).unwrap() {
        assert_eq!(item.category_id.as_deref(), Some("drawing"));
        assert!(!item.can_confirm);
    }
    assert!(
        prepare(&catalog, &["a"]).groups[0]
            .compatible_prediction()
            .is_none()
    );
    assert!(
        catalog
            .change_classification(
                &id("stale-confirm"),
                &old_selection,
                &ClassificationAction::Confirm
            )
            .is_err()
    );
    assert!(!publish_prediction(
        &mut catalog,
        &initial,
        "a",
        "late-old-run",
        "drawing"
    ));
    let replacement = catalog
        .load_classification_setup(&id("expand"))
        .unwrap()
        .unwrap();
    let added = plan.additions()[0].as_str();
    assert!(publish_prediction(
        &mut catalog,
        &replacement,
        "a",
        "current-a",
        added
    ));
    let items = catalog.classification_items(&selections).unwrap();
    assert_eq!(items[0].category_id.as_deref(), Some(added));
    assert!(items[0].can_confirm);
    assert_eq!(items[1].category_id.as_deref(), Some("drawing"));
    assert!(!items[1].can_confirm);
}

#[test]
fn category_addition_preserves_human_choices_and_independent_favorite_changes() {
    let (_directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let observed = super::super::super::prepare(&catalog, &["a"]);
    catalog
        .change_classification(
            &id("correct"),
            &observed,
            &ClassificationAction::Correct(category("drawing")),
        )
        .unwrap();
    let human = super::super::super::prepare(&catalog, &["a"]).groups[0]
        .human
        .clone();
    let plan = plan(&catalog, &evidence(&catalog));
    let selection = catalog
        .prepare_organization_selection(&[selected(&catalog, "a")])
        .unwrap();
    catalog
        .set_organization_favorite("favorite", &selection, true)
        .unwrap();
    catalog
        .apply_category_expansion(&plan, &Arc::new(AtomicBool::new(false)))
        .unwrap();
    assert_eq!(
        super::super::super::prepare(&catalog, &["a"]).groups[0].human,
        human
    );
    assert!(
        catalog
            .inspect_organization_selection(&[selected(&catalog, "a")])
            .unwrap()
            .decisions[0]
            .favorite
    );
}

#[test]
fn cancellation_after_run_insert_rolls_back_the_entire_expansion() {
    let (_directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let initial = catalog
        .load_classification_setup(&id("start"))
        .unwrap()
        .unwrap();
    assert!(publish_prediction(
        &mut catalog,
        &initial,
        "a",
        "initial-a",
        "drawing"
    ));
    let selection = [selected(&catalog, "a")];
    let before_items = catalog.classification_items(&selection).unwrap();
    let plan = plan(&catalog, &evidence(&catalog));
    let before = catalog.load_classification_configuration().unwrap();
    let cancelled = Arc::new(AtomicBool::new(false));
    let cancellation = cancelled.clone();
    catalog
        .connection
        .update_hook(Some(
            move |_: rusqlite::hooks::Action, _: &str, table: &str, _: i64| {
                if table == "classification_runs" {
                    cancellation.store(true, Ordering::Release);
                }
            },
        ))
        .unwrap();
    assert_eq!(
        catalog
            .apply_category_expansion(&plan, &cancelled)
            .unwrap_err()
            .code,
        "classification_cancelled"
    );
    assert!(cancelled.load(Ordering::Acquire));
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
    assert_eq!(
        catalog.classification_items(&selection).unwrap(),
        before_items
    );
    assert!(
        catalog
            .load_category_expansion_snapshot(plan.additions())
            .unwrap()
            .known_categories
            .is_empty()
    );
    assert!(
        catalog
            .load_classification_setup(&id("expand"))
            .unwrap()
            .is_none()
    );
}

#[test]
fn another_current_verified_copy_keeps_comparison_evidence_valid() {
    let (_directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let plan = plan(&catalog, &evidence(&catalog));
    crate::adapters::sqlite_catalog::tests::publish_gallery_fixture(
        &mut catalog,
        "scan-d",
        "root-d",
        "E:\\Fixture",
        &[("d", None, 4)],
    );
    catalog.connection.execute_batch(
        "INSERT INTO library_root_publication_namespaces
             (root_id, root_generation, identity_scheme, identity_value, authority_kind,
              established_catalog_revision, established_unix_ms, updated_unix_ms)
         SELECT root_id, generation, 'windows-file-id-128-v1',
             '0000000000000001:00000000000000000000000000000001', 'foreground_scan', 0, 0, 0
         FROM library_change_root_state WHERE root_id = 'root-d';
         UPDATE asset_locations SET source_revision_token = 'windows-file-change-time-100ns-v1:0000000000000001'
         WHERE location_id = 'd';"
    ).unwrap();
    publish(&mut catalog, "d", 'c');
    let generation = selected(&catalog, "d").source_generation;
    catalog
        .publish_exact_analysis_batch("organization-fixture", &[generation])
        .unwrap();
    catalog
        .connection
        .execute_batch(
            "UPDATE library_change_root_state SET is_active = 0 WHERE root_id = 'root-c'",
        )
        .unwrap();
    assert!(
        catalog
            .apply_category_expansion(&plan, &Arc::new(AtomicBool::new(false)))
            .is_ok()
    );
}

#[test]
fn full_taxonomy_defers_additions_without_dropping_existing_categories() {
    let (_directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let evidence = evidence(&catalog);
    let mut categories = edited_rules("Drawing", "baseline").categories().to_vec();
    categories.extend((1..256).map(|index| {
        CategoryDefinition::new(
            category(&format!("manual-{index}")),
            format!("Collection {index}"),
            vec!["baseline".into()],
        )
        .unwrap()
    }));
    let save = request(
        &catalog,
        "full",
        Taxonomy::new(categories).unwrap(),
        ClassificationConfigurationAction::Save,
    );
    let before = catalog.save_classification_configuration(&save).unwrap();
    let outcome = assess(&catalog, &evidence, "at-capacity").unwrap();
    assert!(outcome.plan.is_none());
    assert_eq!(outcome.capacity_deferred.len(), 1);
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
}

#[test]
fn old_encoder_evidence_is_rejected_after_model_replacement() {
    let (_directory, mut catalog) = super::super::super::fixture();
    start(&mut catalog);
    let evidence = evidence(&catalog);
    let mut save = request(
        &catalog,
        "model-change",
        edited_rules("Drawing", "baseline"),
        ClassificationConfigurationAction::Save,
    );
    let model = ModelCompatibility::new(
        ClassificationRevision::from_bytes([91; 32]),
        ClassificationRevision::from_bytes([92; 32]),
        ClassificationRevision::from_bytes([93; 32]),
        2,
    )
    .unwrap();
    let rules = save.setup.primary().clone();
    let run = ClassificationRun::new(id("model-change"), model, rules.revision(), None).unwrap();
    save.setup = ClassificationAnalysisSetup::new(run, rules, None).unwrap();
    let before = catalog.save_classification_configuration(&save).unwrap();
    assert_eq!(
        assess(&catalog, &evidence, "old-model").err().unwrap().code,
        "classification_changed"
    );
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
}
