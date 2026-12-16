use super::SelectedFiles;
use crate::domain::ScanError;
use crate::domain::file_operation_selection::{FileNamingExample, FileOperationCommand};
use crate::domain::file_operations::FileAction;
use crate::domain::file_template::FileTemplate;
use crate::ports::file_operation_selection::TemplateRead;

pub(super) struct TemplateReview {
    pattern: String,
    rename: bool,
    examples: Vec<FileNamingExample>,
}

pub(super) fn examples(
    selected: &mut SelectedFiles,
    pattern: String,
    rename: bool,
) -> Result<Vec<FileNamingExample>, ScanError> {
    selected.review = None;
    let template = FileTemplate::parse(&pattern, rename)?;
    let examples = selected
        .repository
        .resolve_template(&template, TemplateRead::Examples)?;
    if examples.is_empty() {
        return Err(changed());
    }
    selected.review = Some(TemplateReview {
        pattern,
        rename,
        examples: examples.clone(),
    });
    Ok(examples)
}

pub(super) fn freeze(
    selected: &mut SelectedFiles,
    command: &FileOperationCommand,
) -> Result<(), ScanError> {
    let Some(pattern) = &command.template else {
        return selected.repository.freeze_rule(command.organization_rule);
    };
    let rename = command.action == FileAction::Rename;
    let review = selected.review.as_ref().ok_or_else(changed)?;
    if &review.pattern != pattern || review.rename != rename {
        return Err(changed());
    }
    let template = FileTemplate::parse(pattern, rename)?;
    let actual = selected
        .repository
        .resolve_template(&template, TemplateRead::Freeze)?;
    if actual != review.examples {
        return Err(changed());
    }
    Ok(())
}
fn changed() -> ScanError {
    ScanError::new(
        "file_template_changed",
        "The reviewed naming examples changed",
    )
}
