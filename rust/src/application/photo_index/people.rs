use crate::domain::ScanError;
use crate::domain::photo_people::{FaceEvidence, PhotoPeoplePage, Reference, validate_name};
use crate::ports::photo_index::PeopleStore;
use std::sync::atomic::{AtomicBool, Ordering};

const MINIMUM_SIMILARITY: f32 = 0.50;
const MINIMUM_LEAD: f32 = 0.04;

pub(crate) fn page(cursor: u64, offset: u32) -> Result<PhotoPeoplePage, ScanError> {
    super::store()?.people(cursor, offset)
}

pub(crate) fn rename(id: u64, revision: u64, name: &str) -> Result<u64, ScanError> {
    let name = name.trim();
    validate_name(name)?;
    super::store()?.rename_person(id, revision, name)
}

pub(crate) fn assign(
    db: &impl PeopleStore,
    faces: &mut [FaceEvidence],
    cancel: &AtomicBool,
) -> Result<(), ScanError> {
    let mut assigned = Vec::new();
    for face in faces {
        if cancel.load(Ordering::Acquire) {
            return Err(ScanError::new(
                "photo_index_cancelled",
                "Image indexing cancelled",
            ));
        }
        let candidates = db.references(&face.features)?;
        if let Some(id) = closest(&face.features, &candidates)
            && !assigned.contains(&id)
        {
            face.person = Some(id);
            assigned.push(id);
        }
    }
    Ok(())
}

fn closest(features: &[f32], candidates: &[Reference]) -> Option<u64> {
    let mut best = None;
    let mut first = -1.;
    let mut second = -1.;
    for candidate in candidates {
        let score = features
            .iter()
            .zip(&candidate.features)
            .map(|(a, b)| a * b)
            .sum::<f32>();
        if score > first {
            second = first;
            first = score;
            best = Some(candidate.id);
        } else if score > second {
            second = score;
        }
    }
    best.filter(|_| first >= MINIMUM_SIMILARITY && first - second >= MINIMUM_LEAD)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn people_assignment_requires_a_single_distinct_match() {
        let sample = [1., 0.];
        let reference = |id, score: f32| Reference {
            id,
            features: vec![score, (1. - score * score).sqrt()],
        };
        assert_eq!(closest(&sample, &[]), None);
        assert_eq!(closest(&sample, &[reference(1, 0.47)]), None);
        assert_eq!(
            closest(&sample, &[reference(2, 0.77), reference(1, 0.80)]),
            None
        );
        assert_eq!(
            closest(&sample, &[reference(3, 0.92), reference(1, 0.81)]),
            Some(3)
        );
    }
}
