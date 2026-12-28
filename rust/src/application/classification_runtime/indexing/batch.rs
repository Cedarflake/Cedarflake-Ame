use std::collections::VecDeque;
use std::time::Duration;

use crate::domain::ScanError;
use crate::domain::classification::work::{ClassificationFailureRecovery, ClassificationWorkIssue};
use crate::ports::classification_execution::ClassificationExecutionError;
use crate::ports::semantic_catalog::SemanticCandidate;

use super::super::executor::execution_error;

#[derive(Default)]
pub(super) struct IndexBatch {
    after: String,
    first_revision: Option<u64>,
    pending: std::vec::IntoIter<SemanticCandidate>,
    retries: VecDeque<Source>,
    current: Option<Source>,
    unresolved: Option<String>,
}

struct Source {
    candidate: SemanticCandidate,
    failures: u64,
    due_ms: u64,
    issue: Option<String>,
}

pub(super) enum NextSource<'a> {
    Ready(&'a SemanticCandidate),
    Wait(Duration),
    Drained,
}

impl IndexBatch {
    pub(super) fn after(&self) -> &str {
        &self.after
    }

    pub(super) fn first_revision(&self) -> Option<u64> {
        self.first_revision
    }

    pub(super) fn is_empty(&self) -> bool {
        self.current.is_none() && self.pending.len() == 0 && self.retries.is_empty()
    }

    pub(super) fn admit(&mut self, revision: u64, page: Vec<SemanticCandidate>) {
        self.first_revision.get_or_insert(revision);
        // A retry can finish out of order. Only the catalog page determines
        // the next keyset cursor, and no next page is read until this one drains.
        if let Some(last) = page.last() {
            self.after.clone_from(&last.source.location_id);
        }
        self.pending = page.into_iter();
    }

    pub(super) fn next(&mut self, now_ms: u64) -> NextSource<'_> {
        // Keep a yielded source until it finishes. A due retry precedes untouched
        // photos so the remainder of a large page cannot postpone recovery.
        if self.current.is_none() {
            self.current = if self
                .retries
                .front()
                .is_some_and(|retry| retry.due_ms <= now_ms)
            {
                self.retries.pop_front()
            } else {
                self.pending.next().map(|candidate| Source {
                    candidate,
                    failures: 0,
                    due_ms: 0,
                    issue: None,
                })
            };
        }
        if let Some(source) = &self.current {
            return NextSource::Ready(&source.candidate);
        }
        match self.retries.front() {
            None => NextSource::Drained,
            Some(retry) => NextSource::Wait(Duration::from_millis(retry.due_ms - now_ms)),
        }
    }

    pub(super) fn complete(&mut self) {
        self.current = None;
    }

    pub(super) fn failed(&mut self, error: ScanError, now_ms: u64) -> Result<(), ScanError> {
        let issue = match execution_error(error) {
            ClassificationExecutionError::Blocked(error) => return Err(error),
            ClassificationExecutionError::Work { kind, error } => ClassificationWorkIssue {
                kind,
                code: error.code,
                observed_unix_ms: now_ms,
            },
        };
        let mut source = self
            .current
            .take()
            .expect("an image was selected for analysis");
        if let ClassificationFailureRecovery::RetryAt(due_ms) = issue.recovery(source.failures) {
            source.failures += 1;
            source.due_ms = due_ms;
            source.issue = Some(issue.code);
            let position = self.retries.partition_point(|entry| entry.due_ms <= due_ms);
            self.retries.insert(position, source);
        } else {
            self.unresolved = Some(issue.code);
        }
        Ok(())
    }

    pub(super) fn issue(&self) -> Option<&str> {
        self.unresolved
            .as_deref()
            .or_else(|| self.current.as_ref()?.issue.as_deref())
            .or_else(|| self.retries.front()?.issue.as_deref())
    }
}
