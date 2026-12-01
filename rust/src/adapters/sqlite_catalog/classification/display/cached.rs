use rusqlite::{Connection, OptionalExtension};

use crate::domain::ScanError;
use crate::domain::classification::{ClassificationContent, ClassificationRun};

use super::super::super::database_error;
use super::super::{codec, configuration, operations, predictions};

pub(in crate::adapters::sqlite_catalog::classification) fn reuse_latest(
    connection: &Connection,
    content: &ClassificationContent,
    run: &ClassificationRun,
) -> Result<bool, ScanError> {
    let Some(evidence) = predictions::latest(connection, content, run.configuration())? else {
        return Ok(false);
    };
    let publication: Option<i64> = connection.query_row(
        "SELECT prediction.publication_id FROM classification_prediction_projection AS prediction
         JOIN classification_predictions AS stored USING(publication_id)
         LEFT JOIN classification_display_category_floors AS floor USING(category_id)
         WHERE stored.prediction_id = ?1
           AND prediction.publication_id >= COALESCE(floor.first_publication_id, 1)",
        [evidence.id().as_str()], |row| row.get(0),
    ).optional().map_err(database_error)?;
    let Some(publication) = publication else {
        return Ok(false);
    };
    let taxonomy = configuration::load_rules(connection, &codec::revision(run.primary_rules()))?;
    if super::publish(connection, publication, &evidence, &taxonomy)? {
        operations::publish_catalog(connection)?;
    }
    Ok(true)
}
