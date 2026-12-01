use std::sync::OnceLock;

use serde::Deserialize;

use crate::domain::classification::{CategoryId, ModelCompatibility, PredictionEvidence, Taxonomy};

const SWITCH_SEPARATION: f32 = 0.005;

#[derive(Deserialize)]
struct ModelProfile {
    model: SupportedModel,
}

#[derive(Deserialize)]
struct SupportedModel {
    embedding_space: [u8; 32],
    text_pipeline: [u8; 32],
    dimensions: usize,
}

fn supports(model: ModelCompatibility) -> bool {
    static PROFILE: OnceLock<ModelProfile> = OnceLock::new();
    let profile = PROFILE.get_or_init(|| {
        serde_json::from_str(include_str!(
            "classification_candidate/initial_screening.json"
        ))
        .expect("the bundled classification model profile is valid")
    });
    model.text_identity().embedding_space.bytes() == &profile.model.embedding_space
        && model.text_identity().pipeline.bytes() == &profile.model.text_pipeline
        && model.dimensions() == profile.model.dimensions
}

pub(crate) fn retain_label(
    previous: &PredictionEvidence,
    next: &PredictionEvidence,
    previous_rules: &Taxonomy,
    current_rules: &Taxonomy,
) -> bool {
    if previous.content() != next.content()
        || previous.run().model() != next.run().model()
        || previous.run().refinement() != next.run().refinement()
        || !supports(next.run().model())
    {
        return false;
    }
    let incumbent = &previous.suggestion().leading().category_id;
    let challenger = &next.suggestion().leading().category_id;
    if incumbent == challenger {
        return false;
    }
    let definition = |rules: &Taxonomy, id: &CategoryId| {
        rules
            .categories()
            .iter()
            .find(|category| category.id() == id)
            .map(|category| category.semantic_revision())
    };
    let incumbent_revision = definition(current_rules, incumbent);
    if incumbent_revision.is_none() || incumbent_revision != definition(previous_rules, incumbent) {
        return false;
    }
    if let Some(before) = definition(previous_rules, challenger)
        && Some(before) != definition(current_rules, challenger)
    {
        return false;
    }
    let ranking = next.suggestion();
    let Some(score) = ranking
        .categories()
        .iter()
        .find(|score| &score.category_id == incumbent)
    else {
        return false;
    };
    ranking.leading().similarity - score.similarity <= SWITCH_SEPARATION
}

#[cfg(test)]
pub(crate) mod tests;
