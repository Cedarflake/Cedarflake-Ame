use std::io::{BufWriter, Write};

use crate::adapters::PublicationGuardedFileDiscovery;
use crate::domain::ScanError;
use crate::domain::file_operations::{FileOperationDirectory, FileOperationIssueKind};
use crate::ports::file_operation_exports::{FileExportReportWriter, NativeFileExports};

use super::{
    WindowsFileOperations,
    pending_output::{PendingOutput, unique_suffix},
    scope,
};

impl NativeFileExports for WindowsFileOperations {
    fn organization_directory(
        &self,
        root: &FileOperationDirectory,
        components: &[&str],
    ) -> Result<FileOperationDirectory, ScanError> {
        super::directories::create(root, components)
    }

    fn begin_export_report(
        &self,
        root: &FileOperationDirectory,
    ) -> Result<Box<dyn FileExportReportWriter>, ScanError> {
        let lane = super::mutation_lane().map_err(|issue| report_error(issue.message))?;
        let guard = scope::open_directory(root, FileOperationIssueKind::DestinationChanged)
            .map_err(|issue| report_error(issue.message))?;
        let output =
            PendingOutput::create(&guard).map_err(|error| report_error(error.to_string()))?;
        Ok(Box::new(ReportWriter {
            writer: BufWriter::with_capacity(16 * 1024, output),
            guard,
            root: root.path.clone(),
            name: format!("Ame-Report-{}.txt", unique_suffix()),
            _lane: lane,
        }))
    }
}

struct ReportWriter {
    writer: BufWriter<PendingOutput>,
    guard: PublicationGuardedFileDiscovery,
    root: String,
    name: String,
    _lane: std::sync::MutexGuard<'static, ()>,
}

impl FileExportReportWriter for ReportWriter {
    fn append(&mut self, text: &str) -> Result<(), ScanError> {
        self.writer
            .write_all(text.as_bytes())
            .map_err(|error| report_error(error.to_string()))
    }

    fn finish(mut self: Box<Self>) -> Result<String, ScanError> {
        self.writer
            .flush()
            .and_then(|()| self.writer.get_ref().file().sync_all())
            .map_err(|error| report_error(error.to_string()))?;
        self.writer
            .get_mut()
            .publish(&self.guard.operation_path(&self.name))
            .map_err(|error| report_error(error.to_string()))?;
        Ok(std::path::Path::new(&self.root)
            .join(&self.name)
            .to_string_lossy()
            .into_owned())
    }
}

fn report_error(message: impl Into<String>) -> ScanError {
    ScanError::new("file_export_report_failed", message)
}
