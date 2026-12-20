use rusqlite::params;
use serde_json::json;

use crate::domain::classification::discovery::ConceptId;
use crate::domain::classification::maintenance::managed_category_identity;
use crate::ports::classification_configuration::ClassificationNavigationRepository;

use super::*;

#[test]
fn default_purpose_refinement_retains_admitted_children_without_rewriting_their_history() {
    for purpose in ["photo", "other", "illustration"] {
        let (directory, mut catalog) = fixture();
        publish_group(&mut catalog, &["a"], 'a');
        let parent = legacy_purposes()
            .categories()
            .iter()
            .find(|c| c.id().as_str() == purpose)
            .unwrap()
            .clone();
        let concept = ConceptId::from_bytes([9; 32]);
        let child = CategoryDefinition::new(
            managed_category_identity(concept, Some(parent.id())).unwrap(),
            "A specific purpose".into(),
            vec!["a specific visual subject".into()],
        )
        .unwrap();
        let mut categories = legacy_purposes().categories().to_vec();
        categories.push(child.clone());
        let start = request(
            &catalog,
            "start",
            Taxonomy::new(categories).unwrap(),
            ClassificationConfigurationAction::Enable,
        );
        catalog.save_classification_configuration(&start).unwrap();
        let payload = json!({
            "version": 1,
            "naming": {"kind": "purpose", "category": purpose, "category_revision": codec::revision(parent.semantic_revision()), "label_pattern": "{subject}", "comparison_pattern": "an image of {subject}"},
            "criteria": {"minimum_members": 3},
            "candidates": [{"category": child.id().as_str(), "concept": codec::digest(concept.bytes())}],
        }).to_string();
        catalog
            .connection
            .execute(
                "INSERT INTO classification_maintenance_evidence VALUES ('start', 'start', ?1, ?2)",
                params![
                    blake3::hash(payload.as_bytes()).to_hex().to_string(),
                    payload
                ],
            )
            .unwrap();
        let protected = i64::from(purpose == "photo");
        catalog.connection.execute("INSERT INTO classification_managed_categories VALUES (?1, ?2, ?3, 'start', ?4, ?5, ?6)", params![child.id().as_str(), codec::digest(concept.bytes()), purpose, child.label(), codec::revision(child.semantic_revision()), protected]).unwrap();
        assert!(publish_prediction(
            &mut catalog,
            &start.setup,
            "a",
            "first",
            child.id().as_str()
        ));
        let updated = refresh(&mut catalog, start.setup, &id("refine")).unwrap();
        assert_eq!(members(&mut catalog, purpose), ["a"]);
        let mut scoped = query(Some(purpose), ClassificationReviewFilter::All);
        scoped.root_id = Some("root-a".into());
        assert_eq!(ids(&mut catalog, &scoped), ["a"]);
        assert_eq!(
            catalog
                .classification_items(&[selected(&catalog, "a")])
                .unwrap()[0]
                .parent_category_id
                .as_deref(),
            Some(purpose)
        );
        assert_eq!(
            catalog
                .load_classification_navigation()
                .unwrap()
                .populated_categories,
            [parent.id().clone(), child.id().clone()].into()
        );
        let persisted: String = catalog.connection.query_row("SELECT payload FROM classification_maintenance_evidence WHERE operation_id = 'start'", [], |row| row.get(0)).unwrap();
        assert_eq!(persisted, payload);
        assert_eq!(
            scalar(
                &catalog,
                "SELECT protected FROM classification_managed_categories"
            ),
            protected
        );
        drop(catalog);
        let mut catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
        assert_eq!(members(&mut catalog, purpose), ["a"]);
        let original = if purpose == "other" {
            child.clone()
        } else {
            updated
                .primary()
                .categories()
                .iter()
                .find(|c| c.id() == parent.id())
                .unwrap()
                .clone()
        };
        let replacement = CategoryDefinition::new(
            original.id().clone(),
            original.label().into(),
            vec!["an intentionally different meaning".into()],
        )
        .unwrap();
        let change = edit(&catalog, "edit-meaning", Some(original), Some(replacement));
        catalog.save_classification_term(&change).unwrap();
        assert!(members(&mut catalog, purpose).is_empty());
        assert_eq!(members(&mut catalog, child.id().as_str()), ["a"]);
        assert_eq!(
            catalog
                .classification_items(&[selected(&catalog, "a")])
                .unwrap()[0]
                .parent_category_id,
            None
        );
    }
}
