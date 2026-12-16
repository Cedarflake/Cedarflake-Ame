use super::super::stale_selection;
use super::{
    Destination, FILE_OPERATION_PAGE_SIZE, OrganizationSelection, ScanError, database_error,
    destination, sqlite_unsigned,
};
use crate::domain::file_operation_selection::FileNamingExample;
use crate::domain::file_template::{self, FileTemplate};
use crate::ports::file_operation_selection::TemplateRead;
use rusqlite::{Connection, params};
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};

const SAMPLE_SIZE: usize = 3;

pub(in super::super) fn resolve_template(
    connection: &Connection,
    template: &FileTemplate,
    read: TemplateRead,
    cancelled: &AtomicBool,
) -> Result<Vec<FileNamingExample>, ScanError> {
    let tx = connection.unchecked_transaction().map_err(database_error)?;
    let mut after = 0_i64;
    let mut examples = Vec::with_capacity(SAMPLE_SIZE);
    let limit = if read == TemplateRead::Examples {
        SAMPLE_SIZE
    } else {
        FILE_OPERATION_PAGE_SIZE
    };
    loop {
        let mut rows = tx
            .prepare_cached(
                "SELECT s.ordinal,s.asset_id,s.location_id,s.source_generation,
             a.absolute_path,COALESCE(a.capture_local_time,a.file_local_time)
             FROM temp.file_operation_selection s
             LEFT JOIN asset_locations a ON a.location_id=s.location_id AND a.asset_id=s.asset_id
             AND a.source_generation=s.source_generation
             AND EXISTS(SELECT 1 FROM library_roots r WHERE r.active_scan_id=a.scan_id)
             WHERE s.ordinal>?1 ORDER BY s.ordinal LIMIT ?2",
            )
            .map_err(database_error)?;
        let page = rows
            .query_map(params![after, limit as i64], |row| {
                Ok((
                    row.get::<_, i64>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, String>(2)?,
                    row.get::<_, i64>(3)?,
                    row.get::<_, Option<String>>(4)?,
                    row.get::<_, Option<String>>(5)?,
                ))
            })
            .map_err(database_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(database_error)?;
        if page.is_empty() {
            break;
        }
        for (ordinal, asset_id, location_id, generation, path, date) in page {
            if cancelled.load(Ordering::Acquire) {
                return Err(ScanError::new(
                    "file_operation_selection_closed",
                    "The template read was cancelled",
                ));
            }
            let selection = OrganizationSelection {
                asset_id,
                location_id,
                source_generation: sqlite_unsigned(generation, "source generation")?,
            };
            let file = Path::new(path.as_deref().ok_or_else(stale_selection)?)
                .file_name()
                .and_then(|s| s.to_str())
                .ok_or_else(file_template::invalid)?;
            let components = template.render(
                file,
                sqlite_unsigned(ordinal, "template ordinal")?,
                date.as_deref(),
                |rule| match destination::resolve(&tx, &selection, rule)? {
                    Destination::Folder(name) => Ok(name),
                    _ => Err(file_template::unavailable()),
                },
            )?;
            if examples.len() < SAMPLE_SIZE {
                examples.push(FileNamingExample {
                    original: file.into(),
                    destination: components.join("\\"),
                });
            }
            if read == TemplateRead::Freeze {
                let json =
                    serde_json::to_string(&components).map_err(|_| file_template::invalid())?;
                tx.execute(
                    "UPDATE temp.file_operation_selection SET template_path = ?1,
                     destination_folder = NULL, destination_year = NULL,
                     skip_reason = NULL WHERE ordinal = ?2",
                    params![json, ordinal],
                )
                .map_err(database_error)?;
            }
            after = ordinal;
        }
        if read == TemplateRead::Examples {
            break;
        }
    }
    tx.commit().map_err(database_error)?;
    Ok(examples)
}
