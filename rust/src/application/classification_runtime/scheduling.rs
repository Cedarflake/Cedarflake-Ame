use std::time::Duration;

use crate::domain::ScanError;
use crate::domain::classification::maintenance::CategoryMaintenancePlan;
use crate::ports::classification_execution::ClassificationWorkExecutor;

use super::super::classification_dispatch::{
    ClassificationDispatchEvent, ClassificationDispatchStep as Step,
};
use super::NativeClassificationRuntime;

pub(super) fn run(
    runtime: &mut NativeClassificationRuntime,
) -> Result<Option<CategoryMaintenancePlan>, ScanError> {
    let signals = runtime.control.signals();
    let executor = runtime.dispatcher.resources().1;
    let preferences = executor.preferences;
    executor.feature_resources()?;
    let scheduler = executor.scheduler();
    let mut search = super::interactive::SemanticSearchWorker::start(
        executor.search_executor(),
        runtime.control.search.clone(),
        signals.clone(),
    )?;
    let mut maintenance = super::discovery::CategoryDiscovery::new(super::production::vocabulary);
    let mut semantic = super::semantic::SemanticExecution::default();
    let mut index = super::indexing::SemanticIndexPass::default();
    let outcome = (|| loop {
        let Some((observed, foreground)) = signals.observe_background()? else {
            return Ok(None);
        };
        if runtime.control.search.changing_device()? {
            return Ok(None);
        }
        if let Some(delay) = scheduler.background_delay(foreground)? {
            runtime.dispatcher.resources().1.retire_if_idle()?;
            signals.wait(observed, Some(delay))?;
            continue;
        }
        let indexing = if preferences.search {
            let (catalog, executor) = runtime.dispatcher.resources();
            index.step(
                catalog,
                executor,
                &mut semantic,
                &signals,
                &runtime.control.search,
            )?
        } else {
            Step::Waiting { wake_after: None }
        };
        let classification = if preferences.smart {
            match runtime.dispatcher.step_with_maintenance(&mut maintenance)? {
                ClassificationDispatchEvent::Step(step) => step,
                ClassificationDispatchEvent::Maintenance(plan) => return Ok(Some(plan)),
            }
        } else {
            if matches!(indexing, Step::Waiting { .. }) {
                runtime.dispatcher.resources().1.retire_if_idle()?;
            }
            Step::Waiting { wake_after: None }
        };
        match combine(indexing, classification) {
            Step::Closed => return Ok(None),
            Step::Waiting { wake_after } => signals.wait(observed, wake_after)?,
            Step::Progress => {}
        }
        if runtime.dispatcher.resources().1.take_yielded() {
            signals.wait(observed, Some(Duration::from_millis(25)))?;
        }
    })();
    drop(maintenance);
    if outcome.as_ref().is_err_and(super::device::gpu_failed) {
        runtime.control.search.suspend_for_device_change(None)?;
    }
    let search_stopped = if matches!(outcome, Ok(Some(_))) {
        search.drain_for_maintenance()
    } else {
        search.stop()
    };
    let models_stopped = scheduler.retire();
    let verification_finished = semantic.finish(runtime.dispatcher.resources().0);
    search_stopped?;
    models_stopped?;
    verification_finished?;
    // A search can lose its GPU while the dispatcher is preparing category maintenance.
    // Only the joined worker can tell us whether an uncommitted plan must be recomputed.
    if runtime.control.search.changing_device()? {
        if signals.is_closed()? {
            return Ok(None);
        }
        outcome?;
        return Err(ScanError::new(
            crate::domain::classification_acceleration::GPU_UNAVAILABLE,
            "The selected GPU failed during image search",
        ));
    }
    outcome
}

fn combine(indexing: Step, classification: Step) -> Step {
    match (indexing, classification) {
        (Step::Closed, _) | (_, Step::Closed) => Step::Closed,
        (Step::Progress, _) | (_, Step::Progress) => Step::Progress,
        (Step::Waiting { wake_after: index }, Step::Waiting { wake_after: smart }) => {
            Step::Waiting {
                wake_after: index.into_iter().chain(smart).min(),
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_waiting_index_keeps_its_deadline_without_delaying_other_work() {
        let quiet = Step::Waiting {
            wake_after: Some(Duration::from_secs(3)),
        };
        let retry = Step::Waiting {
            wake_after: Some(Duration::from_secs(5)),
        };
        let idle = Step::Waiting { wake_after: None };
        assert_eq!(combine(quiet, idle), quiet);
        assert_eq!(combine(retry, quiet), quiet);
        assert_eq!(combine(retry, Step::Progress), Step::Progress);
        assert_eq!(combine(Step::Progress, Step::Closed), Step::Closed);
    }
}
