use std::collections::BTreeMap;

use crate::domain::classification_configuration::ClassificationTermsReset;
use crate::domain::organization::OrganizationAlbumIcon;

use super::*;

fn icon_edit(
    catalog: &SqliteCatalog,
    operation: &str,
    selected: &CategoryDefinition,
    expected: Option<OrganizationAlbumIcon>,
    replacement: Option<OrganizationAlbumIcon>,
) -> ClassificationTermChange {
    let mut change = edit(
        catalog,
        operation,
        Some(selected.clone()),
        Some(selected.clone()),
    );
    change.expected_icon = expected;
    change.replacement_icon = replacement;
    change
}

fn catalog_revision(catalog: &SqliteCatalog) -> i64 {
    catalog
        .connection
        .query_row("SELECT revision FROM catalog_state", [], |row| row.get(0))
        .unwrap()
}

#[test]
fn icon_only_edit_persists_without_reanalysis_and_replay_cannot_overwrite_a_newer_choice() {
    let (directory, mut catalog) = fixture();
    let start = request(
        &catalog,
        "start",
        taxonomy(),
        ClassificationConfigurationAction::Enable,
    );
    let before = catalog.save_classification_configuration(&start).unwrap();
    let original_revision = catalog_revision(&catalog);
    let rules = taxonomy();
    let selected = &rules.categories()[0];
    let mut first = icon_edit(
        &catalog,
        "first-icon",
        selected,
        None,
        Some(OrganizationAlbumIcon::Camera),
    );
    assert!(!first.changes_matching());
    let saved = catalog.save_classification_term(&first).unwrap();
    assert_eq!(saved.catalog, before.catalog);
    assert_eq!(saved.dispatch, before.dispatch);
    assert_eq!(
        saved.icons.get(selected.id()),
        Some(&OrganizationAlbumIcon::Camera)
    );
    assert_eq!(catalog_revision(&catalog), original_revision + 1);
    assert!(
        catalog
            .load_classification_setup(&id("first-icon"))
            .unwrap()
            .is_none()
    );
    assert_eq!(
        catalog
            .connection
            .query_row("SELECT COUNT(*) FROM classification_runs", [], |row| row
                .get::<_, i64>(0),)
            .unwrap(),
        1
    );

    let second = icon_edit(
        &catalog,
        "second-icon",
        selected,
        Some(OrganizationAlbumIcon::Camera),
        Some(OrganizationAlbumIcon::Heart),
    );
    let latest = catalog.save_classification_term(&second).unwrap();
    let latest_revision = catalog_revision(&catalog);
    assert_eq!(catalog.save_classification_term(&first).unwrap(), latest);
    assert_eq!(catalog_revision(&catalog), latest_revision);
    first.replacement_icon = Some(OrganizationAlbumIcon::Book);
    assert_eq!(
        catalog.save_classification_term(&first).unwrap_err().code,
        "classification_operation_conflict"
    );
    let stale = icon_edit(
        &catalog,
        "stale-icon",
        selected,
        Some(OrganizationAlbumIcon::Camera),
        None,
    );
    assert_eq!(
        catalog.save_classification_term(&stale).unwrap_err().code,
        "classification_term_changed"
    );
    assert_eq!(catalog.load_classification_configuration().unwrap(), latest);
    assert_eq!(catalog_revision(&catalog), latest_revision);
    drop(catalog);
    let catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    assert_eq!(catalog.load_classification_configuration().unwrap(), latest);
}

#[test]
fn reset_icons_is_atomic_preserves_custom_categories_and_replays_without_clearing_later_edits() {
    let (_directory, mut catalog) = fixture();
    let mut categories = taxonomy().categories().to_vec();
    categories.push(custom());
    let start = request(
        &catalog,
        "start",
        Taxonomy::new(categories.clone()).unwrap(),
        ClassificationConfigurationAction::Enable,
    );
    catalog.save_classification_configuration(&start).unwrap();
    for (index, selected) in categories.iter().enumerate() {
        let change = icon_edit(
            &catalog,
            &format!("icon-{index}"),
            selected,
            None,
            Some(OrganizationAlbumIcon::Camera),
        );
        catalog.save_classification_term(&change).unwrap();
    }
    let defaults = taxonomy()
        .categories()
        .iter()
        .map(|category| (category.id().clone(), category.clone()))
        .collect::<BTreeMap<_, _>>();
    let reset = ClassificationTermsReset::new(
        request(
            &catalog,
            "reset-icons",
            taxonomy(),
            ClassificationConfigurationAction::Save,
        )
        .setup,
        taxonomy().categories().to_vec(),
        &defaults,
    )
    .unwrap()
    .with_expected_icons(
        defaults
            .keys()
            .map(|id| (id.clone(), OrganizationAlbumIcon::Camera))
            .collect(),
    )
    .unwrap();
    assert!(!reset.changes_matching());
    let before = catalog.load_classification_configuration().unwrap();
    let revision = catalog_revision(&catalog);
    catalog
        .connection
        .execute_batch(
            "CREATE TEMP TRIGGER reject_icon_reset BEFORE DELETE ON classification_category_icons
         WHEN OLD.category_id = 'photo' BEGIN SELECT RAISE(ABORT, 'injected reset failure'); END;",
        )
        .unwrap();
    assert!(catalog.reset_all_classification_terms(&reset).is_err());
    assert_eq!(catalog.load_classification_configuration().unwrap(), before);
    assert_eq!(catalog_revision(&catalog), revision);
    catalog
        .connection
        .execute_batch("DROP TRIGGER reject_icon_reset")
        .unwrap();
    let after = catalog.reset_all_classification_terms(&reset).unwrap();
    assert_eq!(after.catalog, before.catalog);
    assert_eq!(after.dispatch, before.dispatch);
    assert_eq!(
        after.icons,
        BTreeMap::from([(custom().id().clone(), OrganizationAlbumIcon::Camera)])
    );
    let later = icon_edit(
        &catalog,
        "later-icon",
        &categories[0],
        None,
        Some(OrganizationAlbumIcon::Book),
    );
    let latest = catalog.save_classification_term(&later).unwrap();
    assert_eq!(
        catalog.reset_all_classification_terms(&reset).unwrap(),
        latest
    );
    let stale = ClassificationTermsReset::new(
        request(
            &catalog,
            "stale-reset",
            taxonomy(),
            ClassificationConfigurationAction::Save,
        )
        .setup,
        taxonomy().categories().to_vec(),
        &defaults,
    )
    .unwrap();
    assert_eq!(
        catalog
            .reset_all_classification_terms(&stale)
            .unwrap_err()
            .code,
        "classification_term_changed"
    );
    assert_eq!(catalog.load_classification_configuration().unwrap(), latest);

    let mut remove = edit(&catalog, "remove-custom", Some(custom()), None);
    remove.expected_icon = Some(OrganizationAlbumIcon::Camera);
    catalog.save_classification_term(&remove).unwrap();
    assert!(
        catalog
            .load_classification_term_icons(&[custom().id().clone()])
            .unwrap()
            .is_empty()
    );
}

#[test]
fn inactive_builtin_icon_survives_configuration_retirement_and_can_be_restored_or_cleared() {
    for replacement in [Some(OrganizationAlbumIcon::Camera), None] {
        let (directory, mut catalog) = fixture();
        let start = request(
            &catalog,
            "start",
            taxonomy(),
            ClassificationConfigurationAction::Enable,
        );
        catalog.save_classification_configuration(&start).unwrap();
        let rules = taxonomy();
        let selected = &rules.categories()[0];
        let change = icon_edit(
            &catalog,
            "icon",
            selected,
            None,
            Some(OrganizationAlbumIcon::Camera),
        );
        catalog.save_classification_term(&change).unwrap();
        let retire = request(
            &catalog,
            "retire",
            Taxonomy::new(vec![taxonomy().categories()[1].clone()]).unwrap(),
            ClassificationConfigurationAction::Save,
        );
        let retired = catalog.save_classification_configuration(&retire).unwrap();
        assert!(!retired.icons.contains_key(selected.id()));
        drop(catalog);
        let mut catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
        assert_eq!(
            catalog
                .load_classification_term_icons(std::slice::from_ref(selected.id()))
                .unwrap()
                .get(selected.id()),
            Some(&OrganizationAlbumIcon::Camera)
        );
        let mut activation = edit(&catalog, "activate", None, Some(selected.clone()));
        activation.bundled_default = Some(selected.clone());
        activation.replacement_icon = replacement;
        assert!(activation.changes_matching());
        let saved = catalog.save_classification_term(&activation).unwrap();
        assert_eq!(saved.icons.get(selected.id()).copied(), replacement);
        assert_eq!(saved.catalog.active_run_id.as_deref(), Some("activate"));
        let clear = icon_edit(&catalog, "clear", selected, replacement, None);
        let cleared = catalog.save_classification_term(&clear).unwrap();
        assert_eq!(cleared.catalog, saved.catalog);
        assert_eq!(cleared.dispatch, saved.dispatch);
        assert!(!cleared.icons.contains_key(selected.id()));
    }
}
