use rusqlite::types::Value;

use super::classification::{PredictionReadStrategy, effective_projection};
use crate::domain::gallery_metadata_filter::valid_date;
use crate::domain::organization::validate_identifier;
use crate::domain::{GalleryCollection, GalleryQuery, ScanError};

pub(super) fn validate(query: &GalleryQuery) -> Result<(), ScanError> {
    let GalleryCollection::OnThisDay {
        today,
        year,
        excluded_roots,
        hidden_assets,
        ..
    } = &query.collection
    else {
        return Ok(());
    };
    if !valid_date(today)
        || year.is_some_and(|y| y == 0 || y >= today[..4].parse::<u16>().unwrap_or_default())
        || excluded_roots.len() > 1024
        || hidden_assets.len() > 16384
        || query.organization_queue.is_some()
        || query.new_since_admission.is_some()
    {
        return Err(ScanError::new(
            "memory_scope_invalid",
            "Invalid local date or exclusions",
        ));
    }
    for id in excluded_roots.iter().chain(hidden_assets) {
        validate_identifier(id)?;
    }
    Ok(())
}

pub(super) fn push_filter(
    collection: &GalleryCollection,
    clauses: &mut Vec<String>,
    parameters: &mut Vec<Value>,
) {
    let GalleryCollection::OnThisDay {
        today,
        year,
        skip_screenshots,
        excluded_roots,
        hidden_assets,
    } = collection
    else {
        return;
    };
    let date = "COALESCE(locations.capture_local_time, locations.file_local_time)";
    clauses.push(format!(
        "substr({date}, 6, 5) = substr(?, 6, 5) AND substr({date}, 1, 4) < substr(?, 1, 4)"
    ));
    parameters.extend([Value::Text(today.clone()), Value::Text(today.clone())]);
    if let Some(year) = year {
        clauses.push(format!("substr({date}, 1, 4) = ?"));
        parameters.push(Value::Text(format!("{year:04}")));
    }
    for (column, ids) in [("root_id", excluded_roots), ("asset_id", hidden_assets)] {
        if !ids.is_empty() {
            clauses.push(format!(
                "locations.{column} NOT IN (SELECT value FROM json_each(?))"
            ));
            parameters.push(Value::Text(serde_json::json!(ids).to_string()));
        }
    }
    if *skip_screenshots {
        // Filename evidence remains useful before optional classification has completed.
        clauses.push(
            "lower(locations.relative_path) NOT LIKE '%screenshot%'
                      AND lower(locations.relative_path) NOT LIKE '%screen shot%'
                      AND locations.relative_path NOT LIKE '%屏幕截图%'
                      AND locations.relative_path NOT LIKE '%スクリーンショット%'"
                .into(),
        );
        let predictions = effective_projection("locations", PredictionReadStrategy::Indexed);
        clauses.push(format!(
            "NOT EXISTS ({predictions} SELECT 1 FROM effective
                         WHERE category_id = 'screenshot' OR category_id LIKE 'screenshot.%')"
        ));
    }
}
