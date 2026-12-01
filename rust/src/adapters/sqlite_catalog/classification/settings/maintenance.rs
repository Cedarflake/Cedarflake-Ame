use std::sync::{
    Arc,
    atomic::{AtomicBool, Ordering},
};

use rusqlite::Connection;

use crate::domain::ScanError;
use crate::domain::classification::maintenance::{
    CategoryExpansionPlan, CategoryExpansionSnapshot,
};
use crate::domain::classification::work::ClassificationDispatchMode;
use crate::domain::classification::{CategoryId, ClassificationContent};
use crate::domain::classification_configuration::ClassificationConfigurationSnapshot;
use crate::ports::classification_configuration::CategoryExpansionRepository;

use super::super::super::exact_duplicates::queries::CURRENT_LOCATIONS;
use super::super::maintenance;
use super::{SqliteCatalog, changed, codec, database_error, load_catalog_revision, operations};

mod identity;
use identity::snapshot;

impl CategoryExpansionRepository for SqliteCatalog {
    fn load_category_expansion_snapshot(
        &self,
        proposed: &[CategoryId],
    ) -> Result<CategoryExpansionSnapshot, ScanError> {
        let transaction = self
            .connection
            .unchecked_transaction()
            .map_err(database_error)?;
        let snapshot = snapshot(&transaction, proposed)?;
        transaction.commit().map_err(database_error)?;
        Ok(snapshot)
    }

    fn apply_category_expansion(
        &mut self,
        plan: &CategoryExpansionPlan,
        cancelled: &Arc<AtomicBool>,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError> {
        check_cancelled(cancelled)?;
        let payload = maintenance::encode(plan)?;
        let digest = request_digest(plan, &payload)?;
        let transaction = self.begin_user_interactive_write()?;
        let previous_revision = load_catalog_revision(&transaction)?;
        let result = super::coverage::interruptible(&transaction, cancelled, |_| {
            if operations::replay(&transaction, &plan.configuration.operation_id, &digest)?
                .is_none()
            {
                let current = snapshot(&transaction, &plan.additions)?;
                let before = &current.configuration;
                let active_generated = current.active_generated_categories();
                if before.catalog.revision != plan.configuration.expected_catalog_revision
                    || before.dispatch.revision != plan.configuration.expected_dispatch_revision
                    || before.dispatch.mode != ClassificationDispatchMode::Automatic
                    || current.model != Some(plan.configuration.setup.run().model())
                    || active_generated != plan.provenance.capacity.active_generated
                    || active_generated.len() + plan.additions.len()
                        > plan.provenance.capacity.maximum_generated
                {
                    return Err(changed());
                }
                if let Some(catalog) = &plan.provenance.capacity.catalog {
                    super::coverage::validate_snapshot(&transaction, &catalog.snapshot)?;
                }
                identity::validate(&current, plan)?;
                validate_sources(&transaction, &plan.sources)?;
                check_cancelled(cancelled)?;
                let display = super::super::display::RetainedDisplay::capture(
                    &transaction,
                    plan.configuration.setup.run(),
                )?;
                super::apply(&transaction, &plan.configuration, &digest)?.ok_or_else(changed)?;
                if let Some(display) = display {
                    display.retain(&transaction)?;
                }
                maintenance::publish(&transaction, plan, &payload)?;
            }
            super::load(&transaction)
        })?;
        check_cancelled(cancelled)?;
        let revision = load_catalog_revision(&transaction)?;
        transaction.commit().map_err(database_error)?;
        self.session
            .gallery_projections
            .classification_committed(previous_revision, revision);
        Ok(result)
    }
}

fn validate_sources(
    connection: &Connection,
    sources: &[ClassificationContent],
) -> Result<(), ScanError> {
    let encoded = source_payload(sources)?;
    let sql = format!(
        "SELECT COUNT(*) FROM json_each(?1) AS proof
         WHERE NOT EXISTS (
             SELECT 1 FROM {CURRENT_LOCATIONS}
             JOIN content_fingerprints AS f ON f.source_generation = l.source_generation
               AND f.byte_length = l.file_size
               AND f.file_identity_scheme IS l.file_identity_scheme
               AND f.file_identity_value IS l.file_identity_value
               AND f.source_revision_token IS l.source_revision_token
             WHERE f.scheme = json_extract(proof.value, '$[0]')
               AND f.digest = json_extract(proof.value, '$[1]')
               AND f.byte_length = json_extract(proof.value, '$[2]')
               AND EXISTS (
                   SELECT 1 FROM gallery_content_fingerprints AS published
                   WHERE published.source_generation = f.source_generation
                     AND published.scheme = f.scheme))"
    );
    let missing: i64 = connection
        .query_row(&sql, [encoded], |row| row.get(0))
        .map_err(database_error)?;
    if missing > 0 {
        return Err(ScanError::new(
            "classification_discovery_sources_changed",
            "The category samples are no longer present in the current catalog",
        ));
    }
    Ok(())
}

fn source_payload(sources: &[ClassificationContent]) -> Result<String, ScanError> {
    if !(2..=512).contains(&sources.len()) {
        return Err(changed());
    }
    let values: Vec<_> = sources
        .iter()
        .map(|content| {
            (
                content.scheme.as_str(),
                codec::digest(&content.digest),
                content.byte_length,
            )
        })
        .collect();
    serde_json::to_string(&values).map_err(|_| changed())
}

fn request_digest(plan: &CategoryExpansionPlan, payload: &str) -> Result<String, ScanError> {
    let mut hasher = blake3::Hasher::new_derive_key("ame.classification.category-expansion.v1");
    operations::field(
        &mut hasher,
        super::request_digest(&plan.configuration)?.as_bytes(),
    );
    operations::field(&mut hasher, plan.evidence.bytes());
    operations::field(&mut hasher, payload.as_bytes());
    operations::field(&mut hasher, source_payload(&plan.sources)?.as_bytes());
    for category in &plan.additions {
        operations::field(&mut hasher, category.as_str().as_bytes());
    }
    Ok(hasher.finalize().to_hex().to_string())
}

fn check_cancelled(cancelled: &AtomicBool) -> Result<(), ScanError> {
    if cancelled.load(Ordering::Acquire) {
        return Err(ScanError::new(
            "classification_cancelled",
            "Classification was cancelled",
        ));
    }
    Ok(())
}
