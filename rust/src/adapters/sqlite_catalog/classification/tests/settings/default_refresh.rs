use crate::application::classification_candidate;
use crate::application::classification_configuration::default_refresh::refresh;
use crate::domain::classification::default_purposes;
use crate::domain::classification::work::{ClassificationWorkPriority, ClassificationWorkTarget};
use crate::domain::classification_configuration::ClassificationDefaultsRefresh;
use crate::domain::classification_review::ClassificationReviewFilter;
use crate::domain::organization::OrganizationAlbumIcon;
use crate::ports::classification_configuration::{
    ClassificationDefaultsRepository, ClassificationTermRepository,
};
use crate::ports::classification_selection::ClassificationSelectionReader;

use super::super::queries::{ids, publish_group, query};
use super::terms::display::publish_prediction;
use super::terms::edit;
use super::*;

mod membership;

fn legacy_purposes() -> Taxonomy {
    let definitions = [
        (
            "illustration",
            vec![
                "a standalone anime illustration or digital character artwork",
                "an anime fan art drawing or illustrated wallpaper",
                "a detailed drawing of a fictional anime character",
                "a standalone cartoon illustration or fantasy painting",
            ],
        ),
        (
            "photo",
            vec![
                "a camera photograph of food, a pet, a person or a physical object",
                "a landscape, travel, street or nature photograph",
                "a real photograph of people, animals, objects or scenery",
                "an everyday camera photo indoors or outdoors",
            ],
        ),
        (
            "other",
            vec![
                "a chart, map, technical drawing or presentation slide",
                "a document, printed page, handwritten note or educational diagram",
                "a logo, icon, graphic design asset or abstract texture",
                "a typographic poster, promotional graphic or informational sign",
            ],
        ),
    ];
    Taxonomy::new(
        definitions
            .into_iter()
            .map(|(name, descriptions)| {
                CategoryDefinition::new(
                    category(name),
                    format!("My {name}"),
                    descriptions.into_iter().map(str::to_owned).collect(),
                )
                .unwrap()
            })
            .collect(),
    )
    .unwrap()
}

fn current_setup(catalog: &SqliteCatalog) -> ClassificationAnalysisSetup {
    let snapshot = catalog.load_classification_configuration().unwrap();
    catalog
        .load_classification_setup(snapshot.dispatch.run_id.as_ref().unwrap())
        .unwrap()
        .unwrap()
}

fn proposal(catalog: &SqliteCatalog, operation: &str) -> ClassificationDefaultsRefresh {
    let previous = current_setup(catalog);
    let defaults = classification_candidate::initial_categories().unwrap();
    let rules = default_purposes::refine(previous.primary(), &defaults)
        .unwrap()
        .unwrap();
    let replacement =
        classification_candidate::prepare(id(operation), rules, previous.run().model()).unwrap();
    ClassificationDefaultsRefresh::new(
        &catalog.load_classification_configuration().unwrap(),
        &previous,
        replacement,
    )
    .unwrap()
}

fn members(catalog: &mut SqliteCatalog, name: &str) -> Vec<String> {
    ids(catalog, &query(Some(name), ClassificationReviewFilter::All))
}

fn predictions(catalog: &SqliteCatalog) -> Vec<String> {
    catalog
        .connection
        .prepare("SELECT payload FROM classification_predictions ORDER BY publication_id")
        .unwrap()
        .query_map([], |row| row.get(0))
        .unwrap()
        .collect::<Result<_, _>>()
        .unwrap()
}

fn request_rematching(catalog: &mut SqliteCatalog, paused: bool, run: &ClassificationRun) {
    let dispatch = catalog.classification_dispatch_state().unwrap();
    let session = id("rematch-session");
    catalog
        .open_classification_session(dispatch.revision, &session)
        .unwrap();
    assert_eq!(
        catalog
            .request_classification_sources(
                &session,
                &[selected(catalog, "a")],
                ClassificationWorkPriority::Requested,
                10
            )
            .unwrap(),
        1
    );
    let lease = catalog.claim_classification_work(&session, 10).unwrap();
    if paused {
        assert!(lease.is_none());
        assert_eq!(
            catalog.classification_dispatch_state().unwrap().mode,
            ClassificationDispatchMode::Paused
        );
        return;
    }
    let lease = lease.unwrap();
    assert!(matches!(
        lease.target,
        ClassificationWorkTarget::VerifySource(_)
    ));
    assert!(catalog.finish_classification_verification(&lease).unwrap());
    let analysis = catalog
        .claim_classification_work(&session, 10)
        .unwrap()
        .unwrap();
    assert!(matches!(
        analysis.target,
        ClassificationWorkTarget::AnalyzeContent { .. }
    ));
    assert_eq!(analysis.run_id, *run.id());
    assert!(catalog.yield_classification_work(&analysis).unwrap());
}

#[test]
fn default_refresh_retains_paused_and_automatic_display_history_and_manual_choices() {
    for paused in [false, true] {
        let (directory, mut catalog) = fixture();
        for (name, digest) in [("a", 'a'), ("b", 'b'), ("c", 'c')] {
            publish_group(&mut catalog, &[name], digest);
        }
        let start = request(
            &catalog,
            "start",
            legacy_purposes(),
            ClassificationConfigurationAction::Enable,
        );
        catalog.save_classification_configuration(&start).unwrap();
        let photo = start
            .setup
            .primary()
            .categories()
            .iter()
            .find(|c| c.id().as_str() == "photo")
            .unwrap();
        let mut icon = edit(&catalog, "icon", Some(photo.clone()), Some(photo.clone()));
        icon.replacement_icon = Some(OrganizationAlbumIcon::Camera);
        catalog.save_classification_term(&icon).unwrap();
        for name in ["a", "b"] {
            assert!(publish_prediction(
                &mut catalog,
                &start.setup,
                name,
                &format!("old-{name}"),
                "photo"
            ));
        }
        let selection = prepare(&catalog, &["c"]);
        catalog
            .change_classification(
                &id("human"),
                &selection,
                &ClassificationAction::Correct(category("photo")),
            )
            .unwrap();
        let mut before = catalog.load_classification_configuration().unwrap();
        if paused {
            catalog
                .change_classification_dispatch(
                    before.dispatch.revision,
                    &ClassificationDispatchCommand::Pause,
                )
                .unwrap();
            before = catalog.load_classification_configuration().unwrap();
        }
        let old_predictions = predictions(&catalog);
        let updated = refresh(&mut catalog, start.setup.clone(), &id("refine")).unwrap();
        let after = catalog.load_classification_configuration().unwrap();
        assert_eq!(after.dispatch.mode, before.dispatch.mode);
        assert_eq!(after.icons, before.icons);
        assert_eq!(updated.run().model(), start.setup.run().model());
        let defaults = classification_candidate::initial_categories().unwrap();
        for saved in start.setup.primary().categories() {
            let current = updated
                .primary()
                .categories()
                .iter()
                .find(|c| c.id() == saved.id())
                .unwrap();
            let bundled = defaults
                .categories()
                .iter()
                .find(|c| c.id() == saved.id())
                .unwrap();
            assert_ne!(
                current.semantic_revision(),
                saved.semantic_revision(),
                "{:?}",
                saved.id()
            );
            assert_eq!(current.semantic_revision(), bundled.semantic_revision());
            assert_eq!(current.label(), saved.label());
        }
        assert_eq!(
            catalog
                .load_classification_setup(start.setup.run().id())
                .unwrap(),
            Some(start.setup.clone())
        );
        assert_eq!(predictions(&catalog), old_predictions);
        assert_eq!(members(&mut catalog, "photo"), ["a", "b", "c"]);
        let shown = catalog
            .classification_items(&[selected(&catalog, "a")])
            .unwrap();
        assert_eq!(shown[0].category_id.as_deref(), Some("photo"));
        assert!(!shown[0].can_confirm);
        assert!(
            prepare(&catalog, &["a"]).groups[0]
                .compatible_prediction()
                .is_none()
        );
        assert!(!publish_prediction(
            &mut catalog,
            &start.setup,
            "a",
            "late-old",
            "other"
        ));
        drop(catalog);
        let mut catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
        assert_eq!(catalog.load_classification_configuration().unwrap(), after);
        assert_eq!(members(&mut catalog, "photo"), ["a", "b", "c"]);
        request_rematching(&mut catalog, paused, updated.run());
        assert!(publish_prediction(
            &mut catalog,
            &updated,
            "a",
            "fresh-a",
            "other"
        ));
        assert!(publish_prediction(
            &mut catalog,
            &updated,
            "c",
            "fresh-c",
            "other"
        ));
        assert_eq!(members(&mut catalog, "photo"), ["b", "c"]);
        assert_eq!(members(&mut catalog, "other"), ["a"]);
        let before_reopen = catalog.load_classification_configuration().unwrap();
        let operation_count = scalar(&catalog, "SELECT COUNT(*) FROM classification_operations");
        assert_eq!(
            refresh(&mut catalog, updated.clone(), &id("reopen")).unwrap(),
            updated
        );
        assert_eq!(
            catalog.load_classification_configuration().unwrap(),
            before_reopen
        );
        assert_eq!(
            scalar(&catalog, "SELECT COUNT(*) FROM classification_operations"),
            operation_count
        );
    }
}

#[test]
fn default_refresh_preserves_custom_and_edited_terms_and_replay_cannot_undo_later_control() {
    let (_directory, mut catalog) = fixture();
    let mut categories = legacy_purposes().categories().to_vec();
    let photo = categories
        .iter_mut()
        .find(|c| c.id().as_str() == "photo")
        .unwrap();
    let custom = CategoryDefinition::new(
        category("custom-photo"),
        "Custom purpose".into(),
        photo.descriptions().to_vec(),
    )
    .unwrap();
    *photo = CategoryDefinition::new(
        category("photo"),
        "Travel".into(),
        vec!["a travel photograph".into()],
    )
    .unwrap();
    let edited = photo.clone();
    categories.push(custom.clone());
    let start = request(
        &catalog,
        "start",
        Taxonomy::new(categories).unwrap(),
        ClassificationConfigurationAction::Enable,
    );
    catalog.save_classification_configuration(&start).unwrap();
    let stale = proposal(&catalog, "stale");
    let renamed = edited.renamed("My travels".into()).unwrap();
    let edit = edit(&catalog, "rename", Some(edited), Some(renamed.clone()));
    let before = catalog.save_classification_term(&edit).unwrap();
    let operations = scalar(&catalog, "SELECT COUNT(*) FROM classification_operations");
    assert!(catalog.refresh_classification_defaults(&stale).is_err());
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
    assert_eq!(
        scalar(&catalog, "SELECT COUNT(*) FROM classification_operations"),
        operations
    );
    let change = proposal(&catalog, "refresh");
    let after = catalog.refresh_classification_defaults(&change).unwrap();
    let categories = after.catalog.taxonomy.as_ref().unwrap().categories();
    assert!(categories.contains(&custom));
    assert!(categories.contains(&renamed));
    assert!(
        categories
            .iter()
            .any(|c| c.id().as_str() == "other" && c.descriptions().len() == 8)
    );
    assert!(current_setup(&catalog).refinement().is_none());
    let stopped = catalog
        .change_classification_dispatch(
            after.dispatch.revision,
            &ClassificationDispatchCommand::Stop,
        )
        .unwrap();
    assert_eq!(
        catalog
            .refresh_classification_defaults(&change)
            .unwrap()
            .dispatch,
        stopped
    );
    assert_eq!(
        catalog.load_classification_configuration().unwrap().catalog,
        after.catalog
    );
}

#[test]
fn default_refresh_rejects_unadmitted_rules_model_changes_and_rolls_back_failed_publication() {
    let (_directory, mut catalog) = fixture();
    let start = request(
        &catalog,
        "start",
        legacy_purposes(),
        ClassificationConfigurationAction::Enable,
    );
    let before = catalog.save_classification_configuration(&start).unwrap();
    let change = proposal(&catalog, "refresh");
    let originals = i64::try_from(start.setup.primary().categories().len()).unwrap();
    let intended = &change.configuration().setup;
    let model = ModelCompatibility::new(
        ClassificationRevision::from_bytes([9; 32]),
        ClassificationRevision::from_bytes([2; 32]),
        ClassificationRevision::from_bytes([3; 32]),
        2,
    )
    .unwrap();
    let foreign = ClassificationAnalysisSetup::new(
        ClassificationRun::new(id("foreign"), model, intended.primary().revision(), None).unwrap(),
        intended.primary().clone(),
        None,
    )
    .unwrap();
    assert!(ClassificationDefaultsRefresh::new(&before, &start.setup, foreign).is_err());
    let arbitrary = request(
        &catalog,
        "arbitrary",
        edited_rules("New purpose", "unrelated descriptions"),
        ClassificationConfigurationAction::Save,
    )
    .setup;
    assert!(ClassificationDefaultsRefresh::new(&before, &start.setup, arbitrary).is_err());
    catalog.connection.execute_batch("CREATE TEMP TRIGGER reject_default_run BEFORE INSERT ON classification_runs WHEN NEW.run_id = 'refresh' BEGIN SELECT RAISE(ABORT, 'fixture publication failure'); END;").unwrap();
    assert!(catalog.refresh_classification_defaults(&change).is_err());
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
    assert!(
        catalog
            .load_classification_setup(&id("refresh"))
            .unwrap()
            .is_none()
    );
    assert_eq!(
        scalar(
            &catalog,
            "SELECT COUNT(*) FROM classification_category_versions"
        ),
        originals
    );
    catalog
        .connection
        .execute_batch("DROP TRIGGER reject_default_run;")
        .unwrap();
    catalog.refresh_classification_defaults(&change).unwrap();
    assert_eq!(
        scalar(
            &catalog,
            "SELECT COUNT(*) FROM classification_category_versions"
        ),
        originals * 2
    );
}
