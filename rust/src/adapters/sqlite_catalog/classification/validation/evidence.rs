use std::collections::BTreeSet;

use rusqlite::{Connection, Row};

use crate::domain::ScanError;
use crate::domain::classification::{CategoryId, ClassificationRun};

use super::super::super::exact_duplicates::read_unsigned;
use super::super::predictions;
use super::{codec, configuration, database_error, invalid_record};

mod batches;

pub(super) fn validate(connection: &Connection) -> Result<(), ScanError> {
    validate_runs(connection)?;
    let mut statement = connection
        .prepare(
            "SELECT prediction_id, configuration_revision, fingerprint_scheme,
                digest, byte_length, payload, run_id FROM classification_predictions",
        )
        .map_err(database_error)?;
    let mut rows = statement
        .query_map([], StoredPrediction::read)
        .map_err(database_error)?
        .map(|row| row.map_err(database_error))
        .peekable();
    while let Some(first) = rows.next().transpose()? {
        let context = PredictionRun::load(connection, &first.run_id)?;
        context.validate(&first)?;
        let rest = std::iter::from_fn(|| {
            rows.next_if(|row| {
                row.as_ref()
                    .is_ok_and(|item| item.run_id == context.run.id().as_str())
            })
        });
        batches::validate(&context, rest)?;
    }
    Ok(())
}

struct StoredPrediction {
    id: String,
    configuration: String,
    scheme: String,
    digest: String,
    length: u64,
    payload: String,
    run_id: String,
}

impl StoredPrediction {
    fn read(row: &Row<'_>) -> rusqlite::Result<Self> {
        Ok(Self {
            id: row.get(0)?,
            configuration: row.get(1)?,
            scheme: row.get(2)?,
            digest: row.get(3)?,
            length: read_unsigned(row, 4)?,
            payload: row.get(5)?,
            run_id: row.get(6)?,
        })
    }

    fn size(&self) -> usize {
        self.payload.len()
            + self.id.len()
            + self.configuration.len()
            + self.scheme.len()
            + self.digest.len()
            + self.run_id.len()
    }
}

struct PredictionRun {
    run: ClassificationRun,
    categories: BTreeSet<CategoryId>,
    configuration: String,
}

impl PredictionRun {
    fn load(connection: &Connection, run_id: &str) -> Result<Self, ScanError> {
        let run = predictions::load_run(connection, run_id)?;
        let taxonomy =
            configuration::load_rules(connection, &codec::revision(run.primary_rules()))?;
        let categories = taxonomy
            .categories()
            .iter()
            .map(|category| category.id().clone())
            .collect();
        Ok(Self {
            configuration: codec::revision(run.configuration()),
            run,
            categories,
        })
    }

    fn validate(&self, row: &StoredPrediction) -> Result<(), ScanError> {
        let evidence = codec::prediction::load(&row.payload, self.run.clone())?;
        let content = evidence.content();
        // RankedPrediction has already rejected duplicate category identities.
        let scores = evidence.initial().categories();
        if scores.len() != self.categories.len()
            || !scores
                .iter()
                .all(|score| self.categories.contains(&score.category_id))
            || evidence.id().as_str() != row.id
            || self.configuration != row.configuration
            || content.scheme.as_str() != row.scheme
            || codec::digest(&content.digest) != row.digest
            || content.byte_length != row.length
        {
            return Err(invalid_record());
        }
        Ok(())
    }
}

fn validate_runs(connection: &Connection) -> Result<(), ScanError> {
    let mut statement = connection.prepare("SELECT run_id, primary_rules, configuration_revision, payload FROM classification_runs").map_err(database_error)?;
    let mut rows = statement.query([]).map_err(database_error)?;
    while let Some(row) = rows.next().map_err(database_error)? {
        let run = codec::decode_run(&row.get::<_, String>(3).map_err(database_error)?)?;
        if run.id().as_str() != row.get::<_, String>(0).map_err(database_error)?
            || codec::revision(run.primary_rules())
                != row.get::<_, String>(1).map_err(database_error)?
            || codec::revision(run.configuration())
                != row.get::<_, String>(2).map_err(database_error)?
        {
            return Err(invalid_record());
        }
        if let Some(refinement) = run.refinement() {
            configuration::load_rules(connection, &codec::revision(refinement.rules))?;
        }
    }
    Ok(())
}
