use super::{classification_runtime, storage_paths};
use crate::domain::{
    LibraryChangeLane, ScanError,
    analysis_settings::{AnalysisChange, AnalysisInventory, AnalysisPreferences, LibraryAnalysis},
};
use crate::ports::analysis_settings::LibraryAnalysisSettings;
use crate::ports::semantic_features::SemanticIndexMaintenance;

fn catalog() -> Result<impl LibraryAnalysisSettings, ScanError> {
    super::catalog_session::open_catalog(
        &storage_paths()?.catalog_path,
        LibraryChangeLane::Recovery,
    )
}

fn search_path() -> Result<std::path::PathBuf, ScanError> {
    Ok(storage_paths()?
        .catalog_path
        .with_file_name("semantic-features"))
}

pub(crate) fn preferences() -> Result<AnalysisPreferences, ScanError> {
    catalog()?.analysis_preferences()
}
pub(crate) fn inventory(kind: LibraryAnalysis) -> Result<AnalysisInventory, ScanError> {
    if kind == LibraryAnalysis::Search {
        return classification_runtime::semantic_index().inventory(&search_path()?);
    }
    catalog()?.inventory(kind)
}

pub(crate) fn change(kind: LibraryAnalysis, change: AnalysisChange) -> Result<(), ScanError> {
    let clear = change == AnalysisChange::Clear;
    let save = || catalog()?.set_analysis(kind, change == AnalysisChange::Enable, clear);
    match kind {
        LibraryAnalysis::Exact | LibraryAnalysis::Similar => save(),
        LibraryAnalysis::Smart | LibraryAnalysis::Search => {
            classification_runtime::while_retired(|| {
                save()?;
                // The store has separate ownership. Stop publication before retiring its rows.
                if clear && kind == LibraryAnalysis::Search {
                    classification_runtime::semantic_index().clear_index(&search_path()?)?;
                }
                Ok(())
            })
        }
    }
}
