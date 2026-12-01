use crate::domain::classification_configuration::ClassificationTermChange;
use crate::domain::classification_review::ClassificationReviewFilter;
use crate::ports::classification_configuration::{
    ClassificationNavigationRepository, ClassificationTermRepository,
};

use super::super::super::queries::{ids, query};
use super::*;

#[test]
fn purpose_membership_includes_children_without_duplicate_rows_or_reverse_inheritance() {
    let (_directory, mut catalog) = super::super::super::fixture();
    let (run, child) = start(&mut catalog);
    assert_eq!(
        catalog
            .load_classification_navigation()
            .unwrap()
            .populated_categories,
        [category("drawing"), child.clone()].into()
    );
    let items = catalog
        .classification_items(&[selected(&catalog, "a")])
        .unwrap();
    assert_eq!(items[0].category_id.as_deref(), Some(child.as_str()));
    assert_eq!(items[0].parent_category_id.as_deref(), Some("drawing"));

    let selection = prepare(&catalog, &["a"]);
    catalog
        .change_classification(
            &id("choose-child"),
            &selection,
            &ClassificationAction::Correct(child.clone()),
        )
        .unwrap();
    assert_eq!(
        catalog
            .load_classification_navigation()
            .unwrap()
            .populated_categories,
        [category("drawing"), child.clone()].into()
    );

    predict_child(&mut catalog, &run, &child, "c", "parent-only", false);
    let parent = query(Some("drawing"), ClassificationReviewFilter::All);
    let detail = query(Some(child.as_str()), ClassificationReviewFilter::All);
    assert_eq!(ids(&mut catalog, &parent), ["a", "b", "c"]);
    assert_eq!(ids(&mut catalog, &detail), ["a", "b"]);
    let mut within_root = parent.clone();
    within_root.root_id = Some("root-a".into());
    assert_eq!(ids(&mut catalog, &within_root), ["a", "b"]);

    let selection = prepare(&catalog, &["b"]);
    catalog
        .change_classification(
            &id("choose-parent"),
            &selection,
            &ClassificationAction::Correct(category("drawing")),
        )
        .unwrap();
    assert_eq!(ids(&mut catalog, &parent), ["a", "b", "c"]);
    assert_eq!(ids(&mut catalog, &detail), ["a"]);
    assert_eq!(
        catalog
            .load_classification_navigation()
            .unwrap()
            .populated_categories,
        [category("drawing"), child].into()
    );
    let items = catalog
        .classification_items(&[selected(&catalog, "b")])
        .unwrap();
    assert_eq!(items[0].category_id.as_deref(), Some("drawing"));
    assert_eq!(items[0].parent_category_id, None);
}

#[test]
fn purpose_membership_survives_renames_but_requires_both_admitted_meanings() {
    for change_parent in [false, true] {
        for change_meaning in [false, true] {
            let (directory, mut catalog) = super::super::super::fixture();
            let (_, child) = start(&mut catalog);
            let rules = catalog
                .load_classification_configuration()
                .unwrap()
                .catalog
                .taxonomy
                .unwrap();
            let changed_id = if change_parent {
                category("drawing")
            } else {
                child.clone()
            };
            let original = rules
                .categories()
                .iter()
                .find(|definition| definition.id() == &changed_id)
                .unwrap()
                .clone();
            let replacement = if change_meaning {
                CategoryDefinition::new(
                    changed_id,
                    original.label().into(),
                    vec!["a different visual meaning".into()],
                )
                .unwrap()
            } else {
                original.renamed("My renamed category".into()).unwrap()
            };
            let baseline = request(
                &catalog,
                "edit",
                rules,
                ClassificationConfigurationAction::Save,
            )
            .setup;
            catalog
                .save_classification_term(&ClassificationTermChange {
                    expected_icon: None,
                    replacement_icon: None,
                    expected: Some(original),
                    replacement: Some(replacement),
                    bundled_default: None,
                    baseline,
                })
                .unwrap();
            drop(catalog);
            let mut catalog =
                SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
            assert_eq!(
                ids(
                    &mut catalog,
                    &query(Some(child.as_str()), ClassificationReviewFilter::All)
                ),
                ["a", "b", "c"]
            );
            let expected_parent_members = if change_meaning {
                vec![]
            } else {
                vec!["a", "b", "c"]
            };
            assert_eq!(
                ids(
                    &mut catalog,
                    &query(Some("drawing"), ClassificationReviewFilter::All)
                ),
                expected_parent_members
            );
            let item = catalog
                .classification_items(&[selected(&catalog, "a")])
                .unwrap()
                .remove(0);
            assert_eq!(item.category_id.as_deref(), Some(child.as_str()));
            assert_eq!(
                item.parent_category_id.as_deref(),
                (!change_meaning).then_some("drawing")
            );
            let mut expected_navigation = [child]
                .into_iter()
                .collect::<std::collections::BTreeSet<_>>();
            if !change_meaning {
                expected_navigation.insert(category("drawing"));
            }
            assert_eq!(
                catalog
                    .load_classification_navigation()
                    .unwrap()
                    .populated_categories,
                expected_navigation
            );
        }
    }
}
