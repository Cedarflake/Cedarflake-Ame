use crate::domain::{GalleryCollection, GalleryQuery, ScanError, photo_index::PhotoIndexKind};
use rusqlite::types::Value;

pub(super) fn validate(query: &GalleryQuery) -> Result<(), ScanError> {
    if let GalleryCollection::Person { person_id, cursor } = &query.collection {
        crate::domain::photo_people::validate_scope(*person_id, *cursor)?;
        if query.organization_queue.is_some() || query.new_since_admission.is_some() {
            return Err(ScanError::new(
                "people_scope_invalid",
                "Cannot review a person as a queue",
            ));
        }
    }
    Ok(())
}

pub(super) fn push_filter(
    collection: &GalleryCollection,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let GalleryCollection::Person { person_id, cursor } = collection else {
        return;
    };
    clauses.push(
        "EXISTS (SELECT 1 FROM photo_observations p
         JOIN people_members m ON m.observation_id=p.id
         WHERE p.kind='people' AND p.pipeline=? AND p.location_id=locations.location_id
           AND p.source_generation=locations.source_generation AND p.asset_id=locations.asset_id
           AND m.person_id=? AND p.id<=?)"
            .into(),
    );
    parameters.extend([
        Value::Text(PhotoIndexKind::People.pipeline().into()),
        Value::Integer(*person_id as i64),
        Value::Integer(*cursor as i64),
    ]);
}
