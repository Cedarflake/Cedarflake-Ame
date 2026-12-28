use std::sync::atomic::{AtomicBool, Ordering};

use crate::domain::classification::work::ClassificationDispatchMode;
use crate::domain::classification::{ClassificationContent, ClassificationRecordId};
use crate::domain::semantic_results::{SEMANTIC_CANDIDATE_WINDOW, SemanticIndexStatus};
use crate::domain::{GalleryQuery, ScanError};
use crate::ports::classification_execution::ClassificationWorkExecutor;
use crate::ports::classification_features::ClassificationFeatureRepository;
use crate::ports::classification_work::ClassificationWorkRepository;
use crate::ports::exact_duplicates::ExactDuplicateRepository;
use crate::ports::image_feature_encoding::ImageFeatureEncoding;
use crate::ports::semantic_catalog::SemanticCatalog;
use crate::ports::semantic_features::SemanticFeatureRepository;

use super::super::classification_dispatch::{
    Admission, ClassificationDispatchSignals, ClassificationDispatchStep as Step,
};
use super::super::semantic_requests::SearchRequests;
use super::executor::NativeExecutor;
use super::semantic::SemanticExecution;

mod batch;
use batch::{IndexBatch, NextSource};
#[cfg(test)]
mod tests;

#[derive(Default)]
pub(super) struct SemanticIndexPass {
    batch: IndexBatch,
    completed_revision: Option<u64>,
    status: SemanticIndexStatus,
}

impl SemanticIndexPass {
    pub(super) fn step(
        &mut self,
        catalog: &mut (impl SemanticCatalog + ExactDuplicateRepository + ClassificationWorkRepository),
        executor: &mut NativeExecutor,
        execution: &mut SemanticExecution,
        signals: &ClassificationDispatchSignals,
        requests: &SearchRequests,
    ) -> Result<Step, ScanError> {
        if self.status.blocked {
            return Ok(Step::Waiting { wake_after: None });
        }
        let automatic =
            catalog.classification_dispatch_state()?.mode == ClassificationDispatchMode::Automatic;
        let active = match signals.admission(automatic)? {
            Admission::Closed => return Ok(Step::Closed),
            Admission::Wait { delay, retire } => {
                // With smart albums off, no classification turn handles foreground retirement.
                if retire && !executor.preferences.smart {
                    executor.retire()?;
                }
                self.status.indexing = false;
                requests.publish_index(self.status.clone())?;
                return Ok(Step::Waiting { wake_after: delay });
            }
            Admission::Ready(active) => active,
        };
        let result = self.advance(
            catalog,
            executor,
            execution,
            active.catalog_revision,
            &active.cancelled,
            signals,
        );
        let step = match result {
            Ok(step) => {
                self.status.issue_code = self.batch.issue().map(str::to_owned);
                step
            }
            Err(_) if active.cancelled.load(Ordering::Acquire) => Step::Progress,
            Err(error) if super::device::gpu_failed(&error) => return Err(error),
            Err(error) => {
                self.status.issue_code = Some(error.code);
                self.status.indexing = false;
                self.status.blocked = true;
                Step::Waiting { wake_after: None }
            }
        };
        if !executor.preferences.smart && matches!(step, Step::Waiting { .. }) {
            signals.idle(active.catalog_revision)?;
        }
        requests.publish_index(self.status.clone())?;
        Ok(step)
    }

    fn advance(
        &mut self,
        catalog: &mut (impl SemanticCatalog + ExactDuplicateRepository),
        executor: &mut NativeExecutor,
        execution: &mut SemanticExecution,
        revision: u64,
        cancelled: &AtomicBool,
        signals: &ClassificationDispatchSignals,
    ) -> Result<Step, ScanError> {
        let resources = executor.feature_resources()?;
        let storage = resources.cache.semantic().storage()?;
        self.status.feature_generation = storage.generation;
        self.status.budget_reached = storage.budget_reached;
        if storage.budget_reached {
            self.status.indexing = false;
            return Ok(Step::Waiting { wake_after: None });
        }
        if self.batch.is_empty() {
            if self.completed_revision == Some(revision) {
                return Ok(Step::Waiting { wake_after: None });
            }
            if self.completed_revision.take().is_some() {
                self.batch = IndexBatch::default();
            }
            let window =
                catalog.semantic_candidates(&GalleryQuery::default(), self.batch.after())?;
            self.status.catalog_revision = window.revision;
            if window.candidates.is_empty() {
                execution.finish(catalog)?;
                return Ok(self.finish_pass(revision));
            }
            self.batch.admit(revision, window.candidates);
        }
        self.status.indexing = true;
        let model = resources.residency.compatibility();
        // A bounded cache-only pass promotes old compatible vectors without reading media.
        let now_ms = signals.unix_ms();
        for _ in 0..SEMANTIC_CANDIDATE_WINDOW {
            super::super::semantic_retrieval::check_cancelled(cancelled)?;
            let candidate = match self.batch.next(now_ms) {
                NextSource::Ready(candidate) => candidate,
                NextSource::Drained => return Ok(Step::Progress),
                NextSource::Wait(delay) => {
                    return Ok(Step::Waiting {
                        wake_after: Some(delay),
                    });
                }
            };
            if let Some(content) = &candidate.content {
                let content = ClassificationContent {
                    scheme: ClassificationRecordId::new(content.scheme().to_owned()).map_err(
                        |error| ScanError::new("semantic_content_invalid", error.to_string()),
                    )?,
                    digest: *content.digest(),
                    byte_length: content.byte_length(),
                };
                if resources
                    .cache
                    .load_image_feature(model, &content)?
                    .is_some()
                {
                    self.batch.complete();
                    continue;
                }
            }
            let result = execution.image(catalog, executor, &candidate.source, cancelled);
            if cancelled.load(Ordering::Acquire) {
                return Ok(Step::Progress);
            }
            match result {
                Ok(_) => self.batch.complete(),
                Err(error) if error.code == "analysis_yielded" => executor.mark_yielded(),
                Err(error) => self.batch.failed(error, signals.unix_ms())?,
            }
            return Ok(Step::Progress);
        }
        Ok(Step::Progress)
    }

    fn finish_pass(&mut self, revision: u64) -> Step {
        // A change behind the cursor needs another pass, even when the last page was empty.
        let started = self.batch.first_revision().unwrap_or(revision);
        self.completed_revision = Some(started);
        self.status.indexing = started != revision;
        if self.status.indexing {
            Step::Progress
        } else {
            Step::Waiting { wake_after: None }
        }
    }
}
