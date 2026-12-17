use rusqlite::{Connection, OptionalExtension, params};

use crate::domain::ScanError;
use crate::domain::file_operation_exports::{
    FileOrganizationDestination as Destination, FileOrganizationRule as Rule, skip_reason,
};
use crate::domain::organization::OrganizationSelection;

use super::super::super::super::{database_error, gallery, organization};

pub(super) fn resolve(
    connection: &Connection,
    selected: &OrganizationSelection,
    rule: Rule,
) -> Result<Destination, ScanError> {
    let (name, missing) = match rule {
        Rule::Template => return Err(crate::domain::file_template::invalid()),
        Rule::Direct => return Ok(Destination::Direct),
        Rule::AlbumYear => {
            let album = match resolve(connection, selected, Rule::Album)? {
                Destination::Folder(name) => name,
                other => return Ok(other),
            };
            return Ok(match date_folder(connection, selected, 4)? {
                Some(year) => Destination::AlbumYear { album, year },
                None => Destination::Skip(skip_reason::MISSING_DATE.into()),
            });
        }
        Rule::Album => {
            let inspection =
                match organization::inspection::load(connection, std::slice::from_ref(selected)) {
                    Ok(value) => value,
                    Err(error) if error.code == "organization_evidence_pending" => {
                        return Ok(Destination::Skip(skip_reason::ALBUM_PENDING.into()));
                    }
                    Err(error) => return Err(error),
                };
            let Some(decision) = inspection.decisions.first() else {
                return Ok(Destination::Skip(skip_reason::MISSING_ALBUM.into()));
            };
            if inspection.decisions.len() != 1 || decision.has_conflict {
                return Ok(Destination::Skip(skip_reason::MULTIPLE_ALBUMS.into()));
            }
            let name = if let Some(album) = &decision.album {
                connection
                    .query_row(
                        "SELECT name FROM organization_albums AS album WHERE album_id = ?1
                     AND NOT EXISTS(SELECT 1 FROM organization_album_retirements AS retired
                       WHERE retired.album_id = album.album_id)",
                        [&album.album_id],
                        |row| row.get::<_, String>(0),
                    )
                    .optional()
                    .map_err(database_error)?
            } else {
                None
            };
            (name, skip_reason::MISSING_ALBUM)
        }
        Rule::Category => {
            let projection = gallery::classification::command_projection("locations");
            let name = connection.query_row(
                &format!("SELECT ({projection}
                   SELECT category.label FROM effective
                   JOIN classification_categories AS category ON category.category_id = effective.category_id)
                 FROM asset_locations AS locations
                 JOIN library_roots AS roots ON roots.active_scan_id = locations.scan_id
                 WHERE locations.location_id = ?1 AND locations.asset_id = ?2 AND locations.source_generation = ?3"),
                params![selected.location_id, selected.asset_id, selected.source_generation as i64],
                |row| row.get::<_, Option<String>>(0),
            )
                .optional().map_err(database_error)?.flatten();
            (name, skip_reason::MISSING_CATEGORY)
        }
        Rule::Date => (
            date_folder(connection, selected, 7)?,
            skip_reason::MISSING_DATE,
        ),
        Rule::Source => {
            let path = connection.query_row(
                "SELECT roots.path FROM library_roots AS roots
                 JOIN asset_locations AS locations ON locations.scan_id = roots.active_scan_id
                 WHERE locations.location_id = ?1 AND locations.asset_id = ?2 AND locations.source_generation = ?3",
                params![selected.location_id, selected.asset_id, selected.source_generation as i64],
                |row| row.get::<_, String>(0),
            )
                .optional().map_err(database_error)?;
            let name = path
                .as_deref()
                .and_then(|path| std::path::Path::new(path).file_name())
                .and_then(|name| name.to_str())
                .map(str::to_owned);
            (name, skip_reason::MISSING_FOLDER)
        }
    };
    Ok(match name.filter(|name| !name.is_empty()) {
        Some(name) => Destination::Folder(name),
        None => Destination::Skip(missing.into()),
    })
}

fn date_folder(
    connection: &Connection,
    selected: &OrganizationSelection,
    length: usize,
) -> Result<Option<String>, ScanError> {
    connection
        .query_row(
            "SELECT substr(COALESCE(locations.capture_local_time, locations.file_local_time), 1, ?4)
             FROM asset_locations AS locations
             JOIN library_roots AS roots ON roots.active_scan_id = locations.scan_id
             WHERE locations.location_id = ?1 AND locations.asset_id = ?2 AND locations.source_generation = ?3",
            params![selected.location_id, selected.asset_id, selected.source_generation as i64, length as i64],
            |row| row.get::<_, Option<String>>(0),
        )
        .optional()
        .map(|value| value.flatten().filter(|name| !name.is_empty()))
        .map_err(database_error)
}
