use super::super::super::{database_error, exact_duplicates::queries::CURRENT_LOCATIONS};
use super::projection;
use crate::domain::{
    ScanError,
    exact_duplicates::EXACT_FINGERPRINT_SCHEME,
    photo_index::{PhotoIndexKind, PhotoObservation},
    photo_quality::{QualityAdvantage, QualityComparison},
    similar_images::{SIMILARITY_SCHEME, review::SimilarityDegree},
};
use rusqlite::{Connection, params};

pub(super) fn compare(
    db: &Connection,
    group: &str,
    degree: SimilarityDegree,
    expected: u64,
) -> Result<Option<(String, QualityAdvantage)>, ScanError> {
    let pipeline = PhotoIndexKind::Quality.pipeline();
    let has_results: bool = db
        .query_row(
            "SELECT EXISTS(SELECT 1 FROM photo_observations WHERE kind='quality' AND pipeline=?1)",
            [pipeline],
            |r| r.get(0),
        )
        .map_err(database_error)?;
    if !has_results || expected < 2 {
        return Ok(None);
    }
    let sql=format!("{} SELECT l.location_id,p.payload FROM {CURRENT_LOCATIONS}
        JOIN visible_members AS v ON v.representative=l.location_id
        LEFT JOIN photo_observations AS p ON p.kind='quality' AND p.pipeline=?5
          AND p.location_id=l.location_id AND p.source_generation=l.source_generation AND p.asset_id=l.asset_id",
        projection::members_cte(projection::MemberScope::Group));
    let mut statement = db.prepare_cached(&sql).map_err(database_error)?;
    let mut rows = statement
        .query(params![
            EXACT_FINGERPRINT_SCHEME,
            SIMILARITY_SCHEME,
            degree.distance(),
            group,
            pipeline
        ])
        .map_err(database_error)?;
    let mut compared = 0;
    let mut ranking = QualityComparison::default();
    while let Some(row) = rows.next().map_err(database_error)? {
        let Some(payload) = row.get::<_, Option<String>>(1).map_err(database_error)? else {
            return Ok(None);
        };
        let Ok(PhotoObservation::Quality(value)) = serde_json::from_str(&payload) else {
            return Ok(None);
        };
        if !value.valid() {
            return Ok(None);
        }
        ranking.include(row.get(0).map_err(database_error)?, value);
        compared += 1;
    }
    Ok(if compared == expected {
        ranking.recommendation()
    } else {
        None
    })
}
