use std::collections::BTreeSet;

use rusqlite::types::Value;

const MAX_INDEXED_TERMS: usize = 64;

pub(super) fn push_text_filter(text: &str, clauses: &mut Vec<String>, parameters: &mut Vec<Value>) {
    let search = text.trim();
    if search.is_empty() {
        return;
    }
    if let Some(candidates) = candidate_terms(search) {
        // Resolve the location key first so active-scan joins seek the candidate
        // instead of scanning every location in the published scan.
        clauses.push(
            "locations.location_id IN (
               SELECT candidate.location_id
               FROM asset_locations AS candidate INDEXED BY asset_locations_gallery_search
               WHERE candidate.gallery_search_id IN (
                 SELECT rowid FROM gallery_search_terms WHERE gallery_search_terms MATCH ?)
             )"
            .to_owned(),
        );
        parameters.push(Value::Text(candidates));
    }
    // Preserve literal substring and SQLite's existing case rules after FTS candidate reduction.
    clauses.push(
        "(instr(lower(locations.absolute_path), lower(?)) > 0 OR \
         instr(lower(locations.relative_path), lower(?)) > 0)"
            .to_owned(),
    );
    parameters.extend([
        Value::Text(search.to_owned()),
        Value::Text(search.to_owned()),
    ]);
}

fn candidate_terms(search: &str) -> Option<String> {
    // Trigrams cannot match shorter strings. NUL also terminates FTS tokenization.
    let character_count = search.chars().count();
    if character_count < 3 || search.contains('\0') {
        return None;
    }
    let term_count = character_count - 2;
    let stride = term_count.div_ceil(MAX_INDEXED_TERMS - 1);
    let mut characters = search.chars();
    let mut previous = [characters.next()?, characters.next()?];
    let mut terms = BTreeSet::new();
    for (index, last) in characters.enumerate() {
        if index % stride == 0 || index + 1 == term_count {
            let term: String = [previous[0], previous[1], last].into_iter().collect();
            terms.insert(format!("\"{}\"", term.replace('"', "\"\"")));
        }
        previous = [previous[1], last];
    }
    Some(terms.into_iter().collect::<Vec<_>>().join(" AND "))
}

pub(super) fn push_image_text(
    filter: &crate::domain::gallery_metadata_filter::GalleryMetadataFilter,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let text = filter.image_text.trim().to_lowercase();
    if text.is_empty() {
        return;
    }
    let mut sql = String::from(
        "(locations.location_id, locations.source_generation, locations.asset_id) IN (
         SELECT location_id,source_generation,asset_id FROM photo_observations
         WHERE kind='text' AND pipeline=? AND id<=? AND instr(search_text,?)>0",
    );
    parameters.push(Value::Text(
        crate::domain::photo_index::PhotoIndexKind::Text
            .pipeline()
            .into(),
    ));
    parameters.push(Value::Integer(
        filter.image_text_cursor.unwrap_or_default() as i64
    ));
    if let Some(terms) = candidate_terms(&text) {
        sql.push_str(
            " AND id IN (SELECT rowid FROM photo_text_terms WHERE photo_text_terms MATCH ?)",
        );
        parameters.push(Value::Text(text));
        parameters.push(Value::Text(terms));
    } else {
        parameters.push(Value::Text(text));
    }
    sql.push(')');
    clauses.push(sql);
}

pub(super) fn push_quality(
    filter: &crate::domain::gallery_metadata_filter::GalleryMetadataFilter,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let Some(quality) = filter.quality else {
        return;
    };
    clauses.push(
        "EXISTS(SELECT 1 FROM photo_observations q
        WHERE q.kind='quality' AND q.pipeline=? AND q.location_id=locations.location_id
          AND q.source_generation=locations.source_generation AND q.asset_id=locations.asset_id
          AND q.id<=? AND instr(' '||q.search_text||' ',?)>0)"
            .to_owned(),
    );
    parameters.push(Value::Text(
        crate::domain::photo_index::PhotoIndexKind::Quality
            .pipeline()
            .into(),
    ));
    parameters.push(Value::Integer(quality.cursor as i64));
    parameters.push(Value::Text(format!(" {} ", quality.issue.key())));
}

pub(super) fn push_place(
    filter: &crate::domain::gallery_metadata_filter::GalleryMetadataFilter,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let Some(place) = &filter.place else { return };
    clauses.push(
        "EXISTS(SELECT 1 FROM photo_observations p
        WHERE p.kind='places' AND p.pipeline=? AND p.location_id=locations.location_id
          AND p.source_generation=locations.source_generation AND p.asset_id=locations.asset_id
          AND p.id<=? AND p.search_text=?)"
            .to_owned(),
    );
    parameters.push(Value::Text(
        crate::domain::photo_index::PhotoIndexKind::Places
            .pipeline()
            .into(),
    ));
    parameters.push(Value::Integer(place.cursor as i64));
    parameters.push(Value::Text(place.area.id.to_string()));
}
