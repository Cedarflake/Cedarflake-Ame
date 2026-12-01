use rusqlite::{Connection, OptionalExtension, params};

use crate::application::classification_label_stability;
use crate::domain::ScanError;
use crate::domain::classification::{PredictionEvidence, Taxonomy};

use super::super::{codec, configuration, database_error};

pub(super) fn retain_previous(
    connection: &Connection,
    next: &PredictionEvidence,
    taxonomy: &Taxonomy,
) -> Result<bool, ScanError> {
    let content = next.content();
    let retained: Option<(String, String)> = connection.query_row(
        "SELECT prediction.payload, run.payload
         FROM classification_display_predictions AS display
         JOIN classification_display_state AS state ON state.generation = display.generation
         JOIN classification_predictions AS prediction USING(publication_id)
         JOIN classification_runs AS run ON run.run_id = prediction.run_id
         LEFT JOIN classification_display_category_floors AS floor ON floor.category_id = display.category_id
         WHERE display.fingerprint_scheme = ?1 AND display.digest = ?2 AND display.byte_length = ?3
           AND display.publication_id >= COALESCE(floor.first_publication_id, 1)",
        params![content.scheme.as_str(), codec::digest(&content.digest),
            super::super::super::sqlite_integer(content.byte_length, "classification content length")?],
        |row| Ok((row.get(0)?, row.get(1)?)),
    ).optional().map_err(database_error)?;
    let Some((payload, run)) = retained else {
        return Ok(false);
    };
    let previous = codec::prediction::load(&payload, codec::decode_run(&run)?)?;
    if previous.suggestion().leading().category_id == next.suggestion().leading().category_id {
        return Ok(false);
    }
    let rules =
        configuration::load_rules(connection, &codec::revision(previous.run().primary_rules()))?;
    Ok(classification_label_stability::retain_label(
        &previous, next, &rules, taxonomy,
    ))
}
