use std::collections::BTreeMap;

use crate::domain::ScanError;
use crate::domain::classification::{CategoryDefinition, CategoryId};
use crate::domain::classification_configuration::{
    ClassificationConfigurationSnapshot, ClassificationTermChange, ClassificationTermsReset,
};
use crate::domain::organization::OrganizationAlbumIcon;
use crate::ports::classification_configuration::{
    ClassificationConfigurationRepository, ClassificationTermRepository,
};

use super::{SqliteCatalog, codec, database_error, operations};

impl ClassificationTermRepository for SqliteCatalog {
    fn load_classification_term_icons(
        &self,
        categories: &[CategoryId],
    ) -> Result<BTreeMap<CategoryId, OrganizationAlbumIcon>, ScanError> {
        super::icons::load_selected(&self.connection, categories)
    }

    fn save_classification_term(
        &mut self,
        change: &ClassificationTermChange,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError> {
        let transaction = self.begin_user_interactive_write()?;
        let operation = change.baseline.run().id();
        let digest = request_digest(change)?;
        if operations::replay(&transaction, operation, &digest)?.is_none() {
            let before = super::load(&transaction)?;
            let current_setup = before
                .catalog
                .active_run_id
                .as_deref()
                .map(|run_id| {
                    super::super::setup::load(&transaction, run_id)?
                        .ok_or_else(super::super::invalid_record)
                })
                .transpose()?;
            let configuration = change.configuration(&before, current_setup.as_ref())?;
            let display = super::super::display::RetainedDisplay::capture(
                &transaction,
                configuration.setup.run(),
            )?;
            super::apply(&transaction, &configuration, &digest)?;
            if let Some(display) = display {
                display.retain(&transaction)?;
            }
            super::super::maintenance::protect_manual_changes(
                &transaction,
                before.catalog.taxonomy.as_ref(),
                configuration.setup.primary(),
            )?;
            let selected = change
                .expected
                .as_ref()
                .or(change.replacement.as_ref())
                .ok_or_else(super::changed)?;
            if super::icons::set(&transaction, selected.id(), change.replacement_icon)?
                && before.catalog.taxonomy.as_ref() == Some(configuration.setup.primary())
            {
                operations::publish_catalog(&transaction)?;
            }
        }
        let snapshot = super::load(&transaction)?;
        transaction.commit().map_err(database_error)?;
        Ok(snapshot)
    }

    fn reset_all_classification_terms(
        &mut self,
        change: &ClassificationTermsReset,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError> {
        if change.definitions().next().is_none() {
            return self.load_classification_configuration();
        }
        let transaction = self.begin_user_interactive_write()?;
        let operation = change.baseline().run().id();
        let digest = reset_digest(change)?;
        if operations::replay(&transaction, operation, &digest)?.is_none() {
            let before = super::load(&transaction)?;
            let current_setup = before
                .catalog
                .active_run_id
                .as_deref()
                .map(|run_id| {
                    super::super::setup::load(&transaction, run_id)?
                        .ok_or_else(super::super::invalid_record)
                })
                .transpose()?;
            if let Some(configuration) = change.configuration(&before, current_setup.as_ref())? {
                let display = super::super::display::RetainedDisplay::capture(
                    &transaction,
                    configuration.setup.run(),
                )?;
                super::apply(&transaction, &configuration, &digest)?;
                if let Some(display) = display {
                    display.retain(&transaction)?;
                }
                super::super::maintenance::protect_manual_changes(
                    &transaction,
                    before.catalog.taxonomy.as_ref(),
                    configuration.setup.primary(),
                )?;
                let mut icons_changed = false;
                for (expected, _) in change.definitions() {
                    icons_changed |= super::icons::set(&transaction, expected.id(), None)?;
                }
                if icons_changed
                    && before.catalog.taxonomy.as_ref() == Some(configuration.setup.primary())
                {
                    operations::publish_catalog(&transaction)?;
                }
            }
        }
        let snapshot = super::load(&transaction)?;
        transaction.commit().map_err(database_error)?;
        Ok(snapshot)
    }
}

fn reset_digest(change: &ClassificationTermsReset) -> Result<String, ScanError> {
    let mut hash = blake3::Hasher::new_derive_key("ame.classification.term-reset.v1");
    operations::field(
        &mut hash,
        codec::encode_run(change.baseline().run())?.as_bytes(),
    );
    for (expected, replacement) in change.definitions() {
        definition(&mut hash, expected);
        definition(&mut hash, replacement);
    }
    if !change.expected_icons().is_empty() {
        operations::field(&mut hash, b"icons");
        for (category, icon) in change.expected_icons() {
            operations::field(&mut hash, category.as_str().as_bytes());
            operations::field(&mut hash, icon.stored().as_bytes());
        }
    }
    Ok(hash.finalize().to_hex().to_string())
}

fn request_digest(change: &ClassificationTermChange) -> Result<String, ScanError> {
    let mut hash = blake3::Hasher::new_derive_key("ame.classification.term-edit.v1");
    operations::field(
        &mut hash,
        codec::encode_run(change.baseline.run())?.as_bytes(),
    );
    for category in [
        &change.expected,
        &change.replacement,
        &change.bundled_default,
    ] {
        match category {
            Some(category) => {
                operations::field(&mut hash, b"definition");
                definition(&mut hash, category);
            }
            None => operations::field(&mut hash, b"absent"),
        }
    }
    if change.expected_icon.is_some() || change.replacement_icon.is_some() {
        operations::field(&mut hash, b"icons");
        for icon in [change.expected_icon, change.replacement_icon] {
            operations::field(&mut hash, icon.map_or("", |icon| icon.stored()).as_bytes());
        }
    }
    Ok(hash.finalize().to_hex().to_string())
}

fn definition(hash: &mut blake3::Hasher, category: &CategoryDefinition) {
    operations::field(hash, category.id().as_str().as_bytes());
    operations::field(hash, category.label().as_bytes());
    operations::field(hash, category.semantic_revision().bytes().as_slice());
}
