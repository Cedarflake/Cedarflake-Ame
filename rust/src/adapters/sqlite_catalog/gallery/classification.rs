use rusqlite::types::Value;

use crate::domain::classification::CategoryId;
use crate::domain::classification_review::ClassificationReviewFilter;
use crate::domain::{GalleryCollection, GalleryQuery, ScanError};

use super::super::classification::category_parents;
use super::duplicates::{DISPLAY_FINGERPRINTS, compatible_fingerprint};
use super::organization::record_expression;

const LATEST_PREDICTIONS: &str = "compatible_predictions AS MATERIALIZED (
       SELECT prediction.* FROM classification_display_projection AS prediction
       JOIN (
         SELECT MAX(publication_id) AS publication_id
         FROM classification_display_projection
         GROUP BY fingerprint_scheme, digest, byte_length
       ) AS latest USING(publication_id)
     ),";

#[derive(Clone, Copy)]
pub(in crate::adapters::sqlite_catalog) enum PredictionReadStrategy {
    Shared,
    Indexed,
}

impl PredictionReadStrategy {
    pub(super) fn for_collection(query: &GalleryQuery) -> Self {
        // Physical scope and search can exclude most predictions before classification runs.
        if query.root_id.is_some()
            || query.folder_relative_path.is_some()
            || !query.search_text.trim().is_empty()
        {
            Self::Indexed
        } else {
            Self::Shared
        }
    }
}

pub(super) fn validate(query: &GalleryQuery) -> Result<(), ScanError> {
    let GalleryCollection::SmartAlbum { category_id, .. } = &query.collection else {
        return Ok(());
    };
    if query.organization_queue.is_some() || query.new_since_admission.is_some() {
        return Err(ScanError::new(
            "classification_scope_invalid",
            "Smart albums cannot use organization queues",
        ));
    }
    if let Some(category) = category_id {
        CategoryId::new(category.clone()).map_err(|_| {
            ScanError::new(
                "classification_scope_invalid",
                "The category identifier is invalid",
            )
        })?;
    }
    Ok(())
}

pub(super) fn push_filter(
    query: &GalleryQuery,
    scope: PredictionReadStrategy,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let GalleryCollection::SmartAlbum {
        category_id,
        review,
    } = &query.collection
    else {
        return;
    };
    let mut conditions = Vec::new();
    if let Some(category) = category_id {
        conditions.push(format!(
            "category_id IN (SELECT ? UNION ALL
             SELECT category_id FROM ({}) AS parents WHERE parent_category_id = ?)",
            category_parents::query()
        ));
        parameters.push(Value::Text(category.clone()));
        parameters.push(Value::Text(category.clone()));
    }
    match review {
        ClassificationReviewFilter::All => {}
        ClassificationReviewFilter::Pending => {
            conditions.push("review IN ('needs_review', 'deferred', 'conflict')".into());
        }
        ClassificationReviewFilter::Confirmed => conditions.push("review = 'confirmed'".into()),
    }
    if conditions.is_empty() {
        return;
    }
    clauses.push(format!(
        "EXISTS ({} SELECT 1 FROM effective WHERE {})",
        effective_projection("locations", scope),
        conditions.join(" AND ")
    ));
}

pub(in crate::adapters::sqlite_catalog) fn effective_projection(
    location: &str,
    scope: PredictionReadStrategy,
) -> String {
    let (shared, predictions) = match scope {
        PredictionReadStrategy::Shared => (
            LATEST_PREDICTIONS,
            prediction_query(location, "compatible_predictions"),
        ),
        PredictionReadStrategy::Indexed => (
            "",
            format!(
                "{} UNION ALL {}",
                prediction_query(location, "classification_current_display_projection"),
                prediction_query(location, "classification_retained_display_projection")
            ),
        ),
    };
    projection(location, shared, &predictions)
}

pub(in crate::adapters::sqlite_catalog) fn command_projection(location: &str) -> String {
    projection(
        location,
        "",
        &prediction_query(location, "classification_prediction_projection"),
    )
}

fn prediction_query(location: &str, predictions: &str) -> String {
    let fingerprint = compatible_fingerprint(location);
    format!(
        "SELECT prediction.category_id, prediction.review, prediction.publication_id
         FROM {DISPLAY_FINGERPRINTS}
         CROSS JOIN {predictions} AS prediction
           ON prediction.fingerprint_scheme = f.scheme AND prediction.digest = f.digest
             AND prediction.byte_length = f.byte_length
         WHERE {fingerprint}"
    )
}

fn projection(location: &str, shared: &str, predictions: &str) -> String {
    let record = record_expression(location);
    // The projection shares the gallery's published/retained display membership.
    // Classification commands independently require fresh content and field authority.
    // Collection reads decode each latest prediction once; point reads retain indexed admission.
    format!(
        "WITH {shared} human AS MATERIALIZED (
             SELECT * FROM classification_human_projection WHERE group_id = {record}
           ), prediction AS MATERIALIZED (
             {predictions} ORDER BY publication_id DESC LIMIT 1
           ), effective AS (
             SELECT CASE
                 WHEN human.choice_count > 1 THEN NULL
                 WHEN human.choice_count = 1 THEN human.category_id
                 ELSE prediction.category_id
               END AS category_id,
               CASE
                 WHEN human.choice_count > 1 THEN 'conflict'
                 WHEN human.choice_count = 1 THEN 'confirmed'
                 WHEN human.deferred = 1 THEN 'deferred'
                 ELSE COALESCE(prediction.review, 'unclassified')
               END AS review,
               prediction.publication_id
             FROM (SELECT 1) AS subject LEFT JOIN human ON 1 LEFT JOIN prediction ON 1
           )"
    )
}

pub(in crate::adapters::sqlite_catalog) fn automatic_categories_query() -> String {
    let fingerprint = compatible_fingerprint("locations");
    // With no explicit category choices, one current location proves each category is populated.
    format!(
        "WITH {LATEST_PREDICTIONS} wanted AS (
            SELECT value AS category_id FROM json_each(?1)
         )
         SELECT wanted.category_id FROM wanted
         WHERE EXISTS (
           SELECT 1 FROM compatible_predictions AS prediction
           CROSS JOIN {DISPLAY_FINGERPRINTS}
             ON f.scheme = prediction.fingerprint_scheme AND f.digest = prediction.digest
               AND f.byte_length = prediction.byte_length
           CROSS JOIN asset_locations AS locations INDEXED BY asset_locations_exact_source
             ON {fingerprint}
           JOIN library_roots AS roots
             ON roots.id = locations.root_id AND roots.active_scan_id = locations.scan_id
           WHERE prediction.category_id = wanted.category_id
         ) LIMIT ?2"
    )
}
