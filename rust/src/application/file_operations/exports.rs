use crate::domain::ScanError;
use crate::domain::file_operation_exports::{
    FileExportRecord, FileExportReport, FileReportLabels, skip_reason,
};
use crate::domain::file_operation_journal::{
    FILE_OPERATION_PAGE_SIZE, FileOperationPhase, FileOperationRecord,
};
use crate::ports::file_operation_catalog::FileOperationCatalog;
use crate::ports::file_operation_exports::{FileExportReportWriter, NativeFileExports};

pub(crate) fn generate(
    catalog: &mut impl FileOperationCatalog,
    native: &impl NativeFileExports,
    batch_id: &str,
    labels: Option<&FileReportLabels>,
) -> Result<Option<FileExportRecord>, ScanError> {
    let Some(mut record) = catalog.load_export(batch_id)? else {
        return Ok(None);
    };
    let labels = labels
        .ok_or_else(|| ScanError::new("file_report_labels_missing", "Report text is missing"))?;
    let result = write(catalog, native, &record, labels);
    record.report = match result {
        Ok(Some(path)) => FileExportReport::Written(path),
        Ok(None) => FileExportReport::NotNeeded,
        Err(error) => FileExportReport::Failed(error),
    };
    catalog.save_export_report(batch_id, &record.report)?;
    Ok(Some(record))
}

struct Report<'a, N> {
    native: &'a N,
    record: &'a FileExportRecord,
    labels: &'a FileReportLabels,
    writer: Option<Box<dyn FileExportReportWriter>>,
}

impl<N: NativeFileExports> Report<'_, N> {
    fn append(&mut self, text: &str) -> Result<(), ScanError> {
        if self.writer.is_none() {
            let mut writer = self.native.begin_export_report(&self.record.batch.root)?;
            let labels = self.labels;
            writer.append(&format!(
                "{}\r\n{}{}\r\n{}{}\r\n{}{}\r\n{}\r\n",
                labels.title,
                labels.time,
                self.record.authorized_at_utc,
                labels.folder,
                self.record.batch.root.path,
                labels.selected,
                self.record.batch.selected_files,
                labels.intro
            ))?;
            self.writer = Some(writer);
        }
        if let Some(writer) = &mut self.writer {
            writer.append(text)?;
        }
        Ok(())
    }
}

fn write(
    catalog: &impl FileOperationCatalog,
    native: &impl NativeFileExports,
    record: &FileExportRecord,
    labels: &FileReportLabels,
) -> Result<Option<String>, ScanError> {
    let mut report = Report {
        native,
        record,
        labels,
        writer: None,
    };
    let mut after = None;
    let mut seen = 0;
    loop {
        let page = catalog.batch_page(&record.batch.batch_id, after, FILE_OPERATION_PAGE_SIZE)?;
        if page.is_empty() {
            break;
        }
        for item in page {
            after = Some(item.authorization.ordinal);
            seen += 1;
            if let Some(text) = exception(&item, labels) {
                report.append(&text)?;
            }
        }
    }
    let mut after = None;
    loop {
        let page = catalog.export_skips(&record.batch.batch_id, after, FILE_OPERATION_PAGE_SIZE)?;
        if page.is_empty() {
            break;
        }
        for item in page {
            after = Some(item.ordinal);
            seen += 1;
            report.append(&format!(
                "\r\n{}{}\r\n{}{}\r\n{}{}\r\n",
                labels.source,
                item.source,
                labels.result,
                labels.skipped,
                labels.reason,
                localized_skip(&item.reason, labels)
            ))?;
        }
    }
    if seen < record.batch.selected_files {
        report.append(&format!(
            "\r\n{}{}\r\n",
            labels.not_started,
            record.batch.selected_files - seen
        ))?;
    }
    report.writer.map(|writer| writer.finish()).transpose()
}

fn localized_skip(raw: &str, labels: &FileReportLabels) -> String {
    let (code, detail) = raw.split_once(':').unwrap_or((raw, ""));
    let message = match code {
        skip_reason::MISSING_DATE => &labels.missing_date,
        skip_reason::ALBUM_PENDING => &labels.album_pending,
        skip_reason::MISSING_ALBUM => &labels.missing_album,
        skip_reason::MULTIPLE_ALBUMS => &labels.multiple_albums,
        skip_reason::MISSING_CATEGORY => &labels.missing_category,
        skip_reason::MISSING_FOLDER => &labels.missing_folder,
        skip_reason::UNAVAILABLE => &labels.unavailable,
        skip_reason::CHANGED => &labels.changed,
        skip_reason::SAME_TARGET => &labels.same_target,
        skip_reason::INVALID_NAME => &labels.invalid_name,
        skip_reason::INVALID_FOLDER => &labels.invalid_folder,
        _ => return raw.to_owned(),
    };
    if detail.is_empty() {
        message.clone()
    } else {
        format!("{message}\r\n{}{detail}", labels.details)
    }
}

fn exception(record: &FileOperationRecord, labels: &FileReportLabels) -> Option<String> {
    let request = &record.authorization.request;
    let checkpoint = &record.checkpoint;
    let actual = checkpoint
        .receipt
        .as_ref()
        .and_then(|receipt| receipt.destination.as_ref())
        .or(checkpoint.copied.as_ref())
        .map(|source| source.state.absolute_path.clone());
    let expected_name = request
        .destination
        .as_ref()
        .map(|destination| destination.name.as_str());
    let actual_name = actual
        .as_deref()
        .and_then(|path| std::path::Path::new(path).file_name())
        .and_then(|name| name.to_str());
    let reason = match checkpoint.phase {
        FileOperationPhase::Published if expected_name == actual_name => return None,
        FileOperationPhase::Published => &labels.renamed,
        FileOperationPhase::Failed => &labels.failed,
        FileOperationPhase::Cancelled => &labels.cancelled,
        FileOperationPhase::NativeCompleted => &labels.pending,
        FileOperationPhase::Copied => &labels.copied,
        _ => &labels.unknown,
    };
    let mut text = format!(
        "\r\n{}{}\r\n{}{reason}\r\n",
        labels.source, request.source.state.absolute_path, labels.result,
    );
    if let Some(actual) = actual {
        text.push_str(&format!("{}{actual}\r\n", labels.actual));
    } else if let Some(target) = &checkpoint.destination {
        text.push_str(&format!(
            "{}{}\r\n",
            labels.planned,
            std::path::Path::new(&target.directory.path)
                .join(&target.name)
                .display()
        ));
    }
    if let Some(issue) = &checkpoint.issue {
        text.push_str(&format!("{}{}\r\n", labels.details, issue.message));
    }
    Some(text)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn report_retries_reuse_the_reason_code_but_apply_current_labels() {
        let stored = format!("{}:C:\\photos\\a.jpg", skip_reason::CHANGED);
        let mut labels = FileReportLabels {
            changed: "first".into(),
            details: " -> ".into(),
            ..Default::default()
        };
        assert_eq!(
            localized_skip(&stored, &labels),
            "first\r\n -> C:\\photos\\a.jpg"
        );
        labels.changed = "second".into();
        assert_eq!(
            localized_skip(&stored, &labels),
            "second\r\n -> C:\\photos\\a.jpg"
        );
        assert_eq!(
            localized_skip("archived:detail", &labels),
            "archived:detail"
        );
    }
}
