use std::collections::HashMap;

use rusqlite::Transaction;

use crate::domain::{GalleryCollection, GalleryQuery, ScanError};

use super::super::gallery_layout_manifest::{MAX_INLINE_LAYOUT_ITEMS, StoredLayoutManifestItem};
use super::super::{MAX_LAYOUT_MANIFEST_CHUNK_ITEMS, database_error, sqlite_u32};

pub(super) fn refresh(
    transaction: &Transaction<'_>,
    query: &GalleryQuery,
    retained: &[StoredLayoutManifestItem],
    items: &mut [StoredLayoutManifestItem],
    source_items: u64,
) -> Result<(), ScanError> {
    let covers_library = query.collection == GalleryCollection::Library
        && query.root_id.is_none()
        && query.folder_relative_path.is_none()
        && query.search_text.is_empty()
        && query.organization_queue.is_none()
        && query.new_since_admission.is_none()
        && query.metadata_filter == Default::default()
        && query.semantic_results.is_none()
        && query.group_filter == Default::default();
    if !covers_library
        || items.len() < 1024
        || source_items > items.len() as u64 * 2
        || source_items > MAX_INLINE_LAYOUT_ITEMS as u64
    {
        for chunk in items.chunks_mut(MAX_LAYOUT_MANIFEST_CHUNK_ITEMS as usize) {
            super::super::gallery_layout_manifest::refresh_dimensions(transaction, chunk)?;
        }
        return Ok(());
    }

    // A dense whole-library projection is cheaper to reconcile in source order than by
    // thousands of random index lookups. The same read snapshot bounds both selections.
    let selected: HashMap<_, _> = retained
        .iter()
        .enumerate()
        .map(|(index, item)| ((item.root_id.as_str(), item.location_id.as_str()), index))
        .collect();
    let mut seen = vec![false; items.len()];
    let mut statement = transaction
        .prepare(
            "SELECT locations.root_id, locations.location_id, locations.width, locations.height
         FROM library_roots AS roots
         CROSS JOIN asset_locations AS locations
           ON locations.root_id = roots.id AND locations.scan_id = roots.active_scan_id
         LIMIT ?1",
        )
        .map_err(database_error)?;
    let mut rows = statement
        .query([MAX_INLINE_LAYOUT_ITEMS as i64 + 1])
        .map_err(database_error)?;
    let mut source_count = 0;
    while let Some(row) = rows.next().map_err(database_error)? {
        source_count += 1;
        let root = row
            .get_ref(0)
            .map_err(database_error)?
            .as_str()
            .map_err(|_| invalid())?;
        let location = row
            .get_ref(1)
            .map_err(database_error)?
            .as_str()
            .map_err(|_| invalid())?;
        if let Some(&index) = selected.get(&(root, location)) {
            if seen[index] {
                return Err(invalid());
            }
            seen[index] = true;
            items[index].width = sqlite_u32(row.get(2).map_err(database_error)?, "layout width")?;
            items[index].height = sqlite_u32(row.get(3).map_err(database_error)?, "layout height")?;
        }
    }
    if source_count != source_items || selected.len() != items.len() || seen.contains(&false) {
        return Err(invalid());
    }
    Ok(())
}

fn invalid() -> ScanError {
    ScanError::new(
        "catalog_query_snapshot_invalid",
        "Selected gallery geometry does not match its read snapshot",
    )
}
