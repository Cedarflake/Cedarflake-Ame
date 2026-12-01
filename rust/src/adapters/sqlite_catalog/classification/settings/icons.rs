use std::collections::BTreeMap;

use rusqlite::{Connection, params, params_from_iter};

use crate::domain::ScanError;
use crate::domain::classification::CategoryId;
use crate::domain::organization::OrganizationAlbumIcon;

use super::{codec, database_error};

pub(super) fn load(
    connection: &Connection,
) -> Result<BTreeMap<CategoryId, OrganizationAlbumIcon>, ScanError> {
    let mut statement = connection
        .prepare(
            "SELECT icon.category_id, icon.icon FROM classification_category_icons AS icon
         JOIN classification_rule_members AS member USING(category_id)
         JOIN classification_state AS state ON state.active_rules = member.rules_revision
         WHERE state.singleton = 1",
        )
        .map_err(database_error)?;
    let rows = statement
        .query_map([], |row| {
            Ok((row.get::<_, String>(0)?, row.get::<_, String>(1)?))
        })
        .map_err(database_error)?;
    let mut icons = BTreeMap::new();
    for row in rows {
        let (category, icon) = row.map_err(database_error)?;
        let icon =
            OrganizationAlbumIcon::from_stored(&icon).ok_or_else(super::super::invalid_record)?;
        icons.insert(codec::category_id(category)?, icon);
    }
    Ok(icons)
}

pub(super) fn set(
    connection: &Connection,
    category: &CategoryId,
    icon: Option<OrganizationAlbumIcon>,
) -> Result<bool, ScanError> {
    let changed = match icon {
        Some(icon) => connection.execute(
            "INSERT INTO classification_category_icons(category_id, icon) VALUES (?1, ?2)
             ON CONFLICT(category_id) DO UPDATE SET icon = excluded.icon
             WHERE classification_category_icons.icon != excluded.icon",
            params![category.as_str(), icon.stored()],
        ),
        None => connection.execute(
            "DELETE FROM classification_category_icons WHERE category_id = ?1",
            [category.as_str()],
        ),
    }
    .map_err(database_error)?;
    Ok(changed != 0)
}

pub(super) fn load_selected(
    connection: &Connection,
    categories: &[CategoryId],
) -> Result<BTreeMap<CategoryId, OrganizationAlbumIcon>, ScanError> {
    let mut icons = BTreeMap::new();
    for batch in categories.chunks(256) {
        let placeholders = std::iter::repeat_n("?", batch.len())
            .collect::<Vec<_>>()
            .join(",");
        let mut statement = connection.prepare(&format!(
            "SELECT category_id, icon FROM classification_category_icons WHERE category_id IN ({placeholders})",
        )).map_err(database_error)?;
        let rows = statement
            .query_map(
                params_from_iter(batch.iter().map(CategoryId::as_str)),
                |row| Ok((row.get::<_, String>(0)?, row.get::<_, String>(1)?)),
            )
            .map_err(database_error)?;
        for row in rows {
            let (category, stored) = row.map_err(database_error)?;
            let icon = OrganizationAlbumIcon::from_stored(&stored)
                .ok_or_else(super::super::invalid_record)?;
            icons.insert(codec::category_id(category)?, icon);
        }
    }
    Ok(icons)
}
