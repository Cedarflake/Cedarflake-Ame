use crate::domain::{
    AssetLocationView, LeasedLibraryChange, LibraryChangeFailure, LibraryChangeIntent,
    LibraryChangeIntentKind, LibraryChangeOrigin, LibraryChangeScope,
};
use crate::ports::IncrementalCatalogRepository;
use crate::ports::media_inspection::GuardedMediaInspector;
use crate::ports::source_publication::PublicationFileSource;

use super::preparation_catalog::PreparationCatalog;
use super::{
    InspectedPath, PathChangeContext, PreparedChange, failure, inspect_path, prepare_path_change,
    push_unique, relocated_file, scan_failure, windows_case_alias,
};

// A target that already moved again can look like a directory to the watcher.
// Use paired-file recovery only when enumeration has no descendants to reconcile.
pub(super) fn is_file_rename_scope(intent: &LibraryChangeIntent, paths: &[String]) -> bool {
    let Some(previous) = intent.previous_relative_path.as_deref() else {
        return false;
    };
    intent.origin == LibraryChangeOrigin::LiveNotification
        && intent.scope == LibraryChangeScope::Subtree
        && intent.kind == LibraryChangeIntentKind::RenameCandidate
        && paths.iter().any(|path| path == previous)
        && paths
            .iter()
            .all(|path| path == previous || path == &intent.relative_path)
}

pub(super) fn prepare_rename_change<Repository>(
    repository: &mut PreparationCatalog<'_, Repository>,
    discovery: &impl PublicationFileSource,
    inspector: &impl GuardedMediaInspector,
    leased: &LeasedLibraryChange,
) -> Result<PreparedChange, LibraryChangeFailure>
where
    Repository: IncrementalCatalogRepository,
{
    let intent = &leased.change.intent;
    let previous_path = intent.previous_relative_path.as_deref().ok_or_else(|| {
        failure(
            "incremental_rename_previous_path_missing",
            "A paired rename requires its previous relative path",
        )
    })?;
    let previous_prior = repository
        .load_incremental_location_by_relative_path(&intent.root_id, previous_path)
        .map_err(scan_failure)?;
    let previous_observed = inspect_path(discovery, previous_path);
    let previous_identity = match &previous_observed {
        InspectedPath::File(file) => file.file_identity.clone(),
        InspectedPath::TerminalMedia { file, .. } => file.file_identity.clone(),
        _ => None,
    };
    let previous_is_absent = match &previous_observed {
        InspectedPath::CatalogAbsent => true,
        InspectedPath::File(_) | InspectedPath::TerminalMedia { .. } => false,
        InspectedPath::PreservedIssue(issue) | InspectedPath::Retry(issue) => {
            return Err(issue.clone());
        }
    };
    let current_observed = inspect_path(discovery, &intent.relative_path);
    // A second move can leave either name empty or occupied by another file.
    // Reconcile both names independently from the original's new location.
    let relocated = if intent.origin == LibraryChangeOrigin::LiveNotification
        && let Some(prior) = &previous_prior
        && displaced(prior, &previous_observed)
        && displaced(prior, &current_observed)
    {
        relocated_file::prepare_displaced_file(
            repository,
            discovery,
            inspector,
            leased,
            prior,
            Vec::new(),
        )?
    } else {
        None
    };
    let transfer_previous = previous_is_absent && relocated.is_none();
    let mut previous = prepare_path_change(
        repository,
        discovery,
        inspector,
        leased,
        PathChangeContext {
            relative_path: previous_path,
            observed: Some(previous_observed),
            candidate_prior: None,
            may_remove_candidate_prior: false,
            removals: Vec::new(),
        },
    )?;
    let candidate_prior = if relocated.is_some() {
        None
    } else {
        previous_prior.clone()
    };
    let mut current = prepare_path_change(
        repository,
        discovery,
        inspector,
        leased,
        PathChangeContext {
            relative_path: &intent.relative_path,
            observed: Some(current_observed),
            candidate_prior,
            may_remove_candidate_prior: transfer_previous,
            removals: Vec::new(),
        },
    )?;
    let current_identity = current
        .mutations
        .iter()
        .find_map(|mutation| mutation.upsert_location.as_ref())
        .and_then(|location| location.file_identity.clone());
    if transfer_previous
        && current
            .mutations
            .iter()
            .any(|mutation| mutation.upsert_location.is_some())
    {
        previous.mutations.clear();
    }
    if windows_case_alias(previous_path, &intent.relative_path)
        && previous_identity.is_some()
        && previous_identity == current_identity
    {
        previous.mutations.clear();
        previous.terminal_media_evidence.clear();
        if let Some(prior) = &previous_prior {
            for mutation in &mut current.mutations {
                if mutation.upsert_location.is_some() {
                    push_unique(&mut mutation.remove_location_ids, prior.location_id.clone());
                }
            }
        }
    }
    if intent.scope == LibraryChangeScope::Path {
        previous.terminal_media_evidence.clear();
    }
    if let Some(moved) = relocated {
        previous.append_observations(moved);
    }
    previous.append_observations(current);
    Ok(previous)
}

fn displaced(prior: &AssetLocationView, observed: &InspectedPath) -> bool {
    let Some(identity) = &prior.file_identity else {
        return false;
    };
    match observed {
        InspectedPath::CatalogAbsent => true,
        InspectedPath::File(file) | InspectedPath::TerminalMedia { file, .. } => file
            .file_identity
            .as_ref()
            .is_some_and(|current| current != identity),
        InspectedPath::PreservedIssue(_) | InspectedPath::Retry(_) => false,
    }
}
