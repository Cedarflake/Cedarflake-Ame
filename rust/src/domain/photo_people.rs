use crate::domain::{AssetLocationView, ScanError};
use serde::{Deserialize, Serialize};

pub(crate) const FEATURES: usize = 128;
pub(crate) const MAX_FACES: usize = 16;

pub struct PhotoPerson {
    pub id: u64,
    pub revision: u64,
    pub name: String,
    pub files: u64,
    pub cover: AssetLocationView,
    pub left: f32,
    pub top: f32,
    pub right: f32,
    pub bottom: f32,
}

pub struct PhotoPeoplePage {
    pub people: Vec<PhotoPerson>,
    pub next_offset: Option<u32>,
    pub has_records: bool,
}

#[derive(Debug, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct FaceEvidence {
    pub rect: [f32; 4],
    pub confidence: f32,
    pub features: Vec<f32>,
    // Only the catalog owner may associate a detection with a local person.
    #[serde(skip)]
    pub person: Option<u64>,
}

impl FaceEvidence {
    pub(crate) fn valid(&self) -> bool {
        let [x, y, right, bottom] = self.rect;
        x < right
            && y < bottom
            && self.rect.iter().all(|v| (0.0..=1.0).contains(v))
            && (0.85..=1.).contains(&self.confidence)
            && normalized(&self.features)
    }
}

pub(crate) fn normalized(features: &[f32]) -> bool {
    features.len() == FEATURES && (features.iter().map(|v| v * v).sum::<f32>() - 1.).abs() < 0.001
}

pub(crate) fn validate_scope(id: u64, cursor: u64) -> Result<(), ScanError> {
    let legal = 1..=i64::MAX as u64;
    if !legal.contains(&id) || !legal.contains(&cursor) {
        return Err(ScanError::new(
            "people_scope_invalid",
            "Invalid person or observation",
        ));
    }
    Ok(())
}

pub(crate) struct Reference {
    pub id: u64,
    pub features: Vec<f32>,
}

pub(crate) fn validate_name(name: &str) -> Result<(), ScanError> {
    if name.chars().count() > 128 || name.chars().any(char::is_control) || name.trim() != name {
        return Err(ScanError::new("people_name_invalid", "Invalid person name"));
    }
    Ok(())
}
