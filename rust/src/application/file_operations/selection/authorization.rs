use std::time::{SystemTime, UNIX_EPOCH};

use crate::domain::ScanError;
use crate::domain::file_operation_exports::{
    FileExportBatch, FileExportSkip, FileOrganizationDestination, FileOrganizationRule,
};
use crate::domain::file_operation_journal::FILE_OPERATION_PAGE_SIZE;
use crate::domain::file_operation_selection::{
    FileOperationCommand, FileOperationSelectionSummary,
};
use crate::domain::file_operations::FileAction;
use crate::domain::organization::validate_identifier;
use crate::ports::file_operation_catalog::FileOperationCatalog;
use crate::ports::file_operation_exports::NativeFilePreparation;
use crate::ports::file_operation_journal::FileOperationJournal;
use crate::ports::file_operation_selection::FileOperationSelectionRepository;

use super::FileOperationSelectionSession;

pub(super) fn record(
    selection: &dyn FileOperationSelectionRepository,
    journal: &mut impl FileOperationCatalog,
    native: &dyn NativeFilePreparation,
    batch_id: &str,
    command: &FileOperationCommand,
    summary: &FileOperationSelectionSummary,
    session: &FileOperationSelectionSession,
) -> Result<u64, ScanError> {
    validate_identifier(batch_id)?;
    if journal.batch_count(batch_id)? != 0 || journal.load_export(batch_id)?.is_some() {
        return Err(ScanError::new(
            "file_operation_batch_exists",
            "This operation identifier is already recorded",
        ));
    }
    validate(command, summary)?;
    if summary.cleanup.is_some() {
        super::retained::validate(selection, native, session)?;
    }
    let directory = command
        .destination_directory
        .as_deref()
        .map(|path| native.inspect_directory(path))
        .transpose()
        .map_err(|error| ScanError::new("file_operation_destination_unavailable", error.message))?;
    let authorized_unix_ms = now();
    // A shareable metadata copy must never be accompanied by a report
    // containing source paths. Its per-file outcomes stay in local history.
    let report_root = directory
        .as_ref()
        .filter(|_| command.metadata_edit.is_none());
    if let Some(root) = report_root {
        journal.begin_export(&FileExportBatch {
            batch_id: batch_id.to_owned(),
            authorized_unix_ms,
            action: command.action,
            rule: command.organization_rule,
            selected_files: summary.file_count,
            root: root.clone(),
        })?;
    }
    let mut after = None;
    let mut prepared = 0;
    let mut executable = 0;
    let result = (|| {
        loop {
            session.check()?;
            let page = selection.page(after)?;
            if page.is_empty() {
                break;
            }
            let mut authorized = Vec::with_capacity(page.len());
            let mut skipped = Vec::new();
            for candidate in page {
                session.check()?;
                session
                    .progress
                    .lock()
                    .unwrap_or_else(|error| error.into_inner())
                    .current_path = Some(candidate.location.display_path.clone());
                after = Some(candidate.ordinal);
                if command.metadata_edit.is_some()
                    && !matches!(
                        candidate.organization_destination,
                        FileOrganizationDestination::Direct
                    )
                {
                    return Err(ScanError::new(
                        "file_metadata_edit_invalid",
                        "Metadata changes require the original filename",
                    ));
                }
                if let FileOrganizationDestination::Skip(reason) =
                    &candidate.organization_destination
                {
                    skipped.push(FileExportSkip {
                        ordinal: candidate.ordinal,
                        source: candidate.location.absolute_path.clone(),
                        reason: reason.clone(),
                    });
                } else {
                    match super::candidate::authorize(
                        &candidate,
                        command,
                        directory.as_ref(),
                        native,
                        batch_id,
                        authorized_unix_ms,
                    ) {
                        Ok(item) => authorized.push(item),
                        Err(error) if report_root.is_some() => skipped.push(FileExportSkip {
                            ordinal: candidate.ordinal,
                            source: candidate.location.absolute_path.clone(),
                            reason: skip_reason(&error),
                        }),
                        Err(error) => return Err(error),
                    }
                }
            }
            if !authorized.is_empty() {
                journal.authorize(&authorized)?;
            }
            if !skipped.is_empty() {
                journal.record_export_skips(batch_id, &skipped)?;
            }
            executable += authorized.len() as u64;
            prepared += (authorized.len() + skipped.len()) as u64;
            let mut progress = session
                .progress
                .lock()
                .unwrap_or_else(|error| error.into_inner());
            progress.total_files = summary.file_count;
            progress.prepared_files = prepared;
        }
        if prepared != summary.file_count {
            return Err(ScanError::new(
                "file_operation_selection_changed",
                "The physical selection changed during preparation",
            ));
        }
        Ok(executable)
    })();
    if let Err(error) = result {
        retire(journal, batch_id).map_err(|retirement| {
            ScanError::new(
                "file_operation_preparation_retirement_failed",
                format!(
                    "{}; unable to retire unstarted records: {}",
                    error.message, retirement.message
                ),
            )
        })?;
        return Err(error);
    }
    result
}

pub(super) fn validate(
    command: &FileOperationCommand,
    summary: &FileOperationSelectionSummary,
) -> Result<(), ScanError> {
    if (summary.merged_group_count.is_some() || summary.cleanup.is_some())
        && !matches!(
            command.action,
            FileAction::Recycle | FileAction::DeletePermanently
        )
    {
        return Err(ScanError::new(
            "file_operation_command_invalid",
            "A whole-group deletion selection cannot authorize another file action",
        ));
    }
    if summary.file_count == 0 {
        return Err(ScanError::new(
            "file_operation_selection_empty",
            "There are no files to delete",
        ));
    }
    command
        .action
        .validate_metadata(command.metadata_edit.as_ref())?;
    if command.metadata_edit.is_some() && command.organization_rule != FileOrganizationRule::Direct
    {
        return Err(ScanError::new(
            "file_metadata_edit_invalid",
            "Metadata changes preserve each original filename",
        ));
    }
    let template = command.organization_rule == FileOrganizationRule::Template;
    if template != command.template.is_some() {
        return Err(crate::domain::file_template::invalid());
    }
    let valid = match command.action {
        FileAction::Copy | FileAction::Move => {
            command
                .destination_directory
                .as_ref()
                .is_some_and(|path| !path.is_empty())
                && command.new_name.is_none()
        }
        FileAction::Rename => {
            command.destination_directory.is_none()
                && if template {
                    command.new_name.is_none() && summary.file_count > 1
                } else {
                    command
                        .new_name
                        .as_ref()
                        .is_some_and(|name| !name.is_empty())
                        && summary.file_count == 1
                        && command.organization_rule == FileOrganizationRule::Direct
                }
        }
        FileAction::UpdateMetadata | FileAction::Recycle | FileAction::DeletePermanently => {
            command.destination_directory.is_none()
                && command.new_name.is_none()
                && command.organization_rule == FileOrganizationRule::Direct
        }
    };
    if valid {
        Ok(())
    } else {
        Err(ScanError::new(
            "file_operation_command_invalid",
            "The file action and its destination do not match",
        ))
    }
}

pub(super) fn retire(
    journal: &mut dyn FileOperationJournal,
    batch_id: &str,
) -> Result<(), ScanError> {
    let mut after = None;
    loop {
        let page = journal.batch_page(batch_id, after, FILE_OPERATION_PAGE_SIZE)?;
        if page.is_empty() {
            return Ok(());
        }
        after = page.last().map(|record| record.authorization.ordinal);
        journal.cancel_unstarted(
            &page.iter().map(|record| record.id).collect::<Vec<_>>(),
            now(),
        )?;
    }
}

fn skip_reason(error: &ScanError) -> String {
    use crate::domain::file_operation_exports::skip_reason as reason;
    let code = match error.code.as_str() {
        "file_operation_source_unavailable" => reason::UNAVAILABLE,
        "file_operation_source_changed" => reason::CHANGED,
        "file_operation_same_destination" => reason::SAME_TARGET,
        "file_organization_name_invalid" | "file_operation_name_invalid" => reason::INVALID_NAME,
        _ => reason::INVALID_FOLDER,
    };
    format!(
        "{code}:{}",
        error.message.chars().take(1000).collect::<String>()
    )
}

fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .ok()
        .and_then(|value| i64::try_from(value.as_millis()).ok())
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn modifying_the_original_requires_explicit_metadata_authority_without_a_target() {
        let mut summary = FileOperationSelectionSummary {
            file_count: 2,
            total_bytes: 80,
            merged_group_count: None,
            cleanup: None,
        };
        let mut command = FileOperationCommand {
            action: FileAction::Copy,
            destination_directory: None,
            organization_rule: FileOrganizationRule::Direct,
            template: None,
            new_name: None,
            metadata_edit: Some(crate::domain::media_metadata::PhotoMetadataEdit {
                strip_private: true,
                capture_time: None,
                shift_minutes: None,
                camera_make: None,
                camera_model: None,
                artist: None,
            }),
        };
        assert!(validate(&command, &summary).is_err());
        command.action = FileAction::UpdateMetadata;
        assert!(validate(&command, &summary).is_ok());
        command.destination_directory = Some("other".into());
        assert!(validate(&command, &summary).is_err());
        command.destination_directory = None;
        summary.merged_group_count = Some(1);
        assert!(validate(&command, &summary).is_err());
        summary.merged_group_count = None;
        command.metadata_edit = None;
        assert!(validate(&command, &summary).is_err());
    }

    #[test]
    fn expanded_group_authority_is_limited_to_confirmed_deletion() {
        let mut summary = FileOperationSelectionSummary {
            file_count: 2,
            total_bytes: 40,
            merged_group_count: Some(1),
            cleanup: None,
        };
        let mut command = FileOperationCommand {
            metadata_edit: None,
            action: FileAction::Recycle,
            destination_directory: None,
            new_name: None,
            template: None,
            organization_rule: FileOrganizationRule::Direct,
        };
        assert!(validate(&command, &summary).is_ok());
        command.action = FileAction::DeletePermanently;
        assert!(validate(&command, &summary).is_ok());
        command.action = FileAction::Copy;
        command.destination_directory = Some("D:\\Export".into());
        assert_eq!(
            validate(&command, &summary).unwrap_err().code,
            "file_operation_command_invalid"
        );
        summary.merged_group_count = None;
        assert!(validate(&command, &summary).is_ok());
    }
}
