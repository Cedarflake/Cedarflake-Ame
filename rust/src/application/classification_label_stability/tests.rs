use super::*;
use crate::domain::classification::{
    CategoryDefinition, CategoryScore, ClassificationContent, ClassificationRecordId,
    ClassificationRevision, ClassificationRun, RankedPrediction, ReviewRecommendation,
};

pub(crate) fn model() -> ModelCompatibility {
    let profile: ModelProfile = serde_json::from_str(include_str!(
        "../classification_candidate/initial_screening.json"
    ))
    .unwrap();
    ModelCompatibility::new(
        ClassificationRevision::from_bytes(profile.model.embedding_space),
        ClassificationRevision::from_bytes([7; 32]),
        ClassificationRevision::from_bytes(profile.model.text_pipeline),
        profile.model.dimensions,
    )
    .unwrap()
}

fn rules(incumbent: Option<&str>, challenger: &str) -> Taxonomy {
    let mut definitions = vec![
        CategoryDefinition::new(
            CategoryId::new("a".into()).unwrap(),
            "A".into(),
            vec![challenger.into()],
        )
        .unwrap(),
    ];
    if let Some(description) = incumbent {
        definitions.push(
            CategoryDefinition::new(
                CategoryId::new("b".into()).unwrap(),
                "B".into(),
                vec![description.into()],
            )
            .unwrap(),
        );
    }
    Taxonomy::new(definitions).unwrap()
}

fn prediction(
    rules: &Taxonomy,
    scores: &[(&str, f32)],
    model: ModelCompatibility,
    digest: u8,
) -> PredictionEvidence {
    let id = ClassificationRecordId::new("test".into()).unwrap();
    PredictionEvidence::new(
        id.clone(),
        ClassificationRun::new(id.clone(), model, rules.revision(), None).unwrap(),
        ClassificationContent {
            scheme: id,
            digest: [digest; 32],
            byte_length: 100,
        },
        RankedPrediction::new(
            rules.revision(),
            model,
            scores
                .iter()
                .map(|(id, similarity)| CategoryScore {
                    category_id: CategoryId::new((*id).into()).unwrap(),
                    similarity: *similarity,
                })
                .collect(),
        )
        .unwrap(),
        None,
        ReviewRecommendation::Uncalibrated,
    )
    .unwrap()
}

#[test]
fn close_or_tied_challenger_keeps_incumbent_but_clear_win_replaces_it() {
    let rules = rules(Some("incumbent"), "challenger");
    let previous = prediction(&rules, &[("a", 0.05), ("b", 0.1)], model(), 1);
    for (advantage, retain) in [
        (0.0, true),
        (0.004, true),
        (0.005, true),
        (0.006, false),
        (0.1, false),
    ] {
        let next = prediction(&rules, &[("a", advantage), ("b", 0.0)], model(), 1);
        assert_eq!(
            retain_label(&previous, &next, &rules, &rules),
            retain,
            "advantage {advantage}"
        );
    }
}

#[test]
fn changed_meanings_retirement_content_and_encoder_release_the_old_label() {
    let original = rules(Some("incumbent"), "challenger");
    let previous = prediction(&original, &[("a", 0.05), ("b", 0.1)], model(), 1);
    for changed in [
        rules(Some("edited incumbent"), "challenger"),
        rules(Some("incumbent"), "edited challenger"),
        rules(None, "challenger"),
    ] {
        let scores: Vec<_> = changed
            .categories()
            .iter()
            .map(|definition| {
                (
                    definition.id().as_str(),
                    if definition.id().as_str() == "a" {
                        0.104
                    } else {
                        0.1
                    },
                )
            })
            .collect();
        let next = prediction(&changed, &scores, model(), 1);
        assert!(!retain_label(&previous, &next, &original, &changed));
    }
    let next = prediction(&original, &[("a", 0.104), ("b", 0.1)], model(), 2);
    assert!(!retain_label(&previous, &next, &original, &original));
    let other = ModelCompatibility::new(
        ClassificationRevision::from_bytes([8; 32]),
        ClassificationRevision::from_bytes([7; 32]),
        model().text_identity().pipeline,
        model().dimensions(),
    )
    .unwrap();
    let next = prediction(&original, &[("a", 0.104), ("b", 0.1)], other, 1);
    assert!(!retain_label(&previous, &next, &original, &original));
}
