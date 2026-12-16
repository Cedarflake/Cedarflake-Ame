use crate::domain::{
    ScanError,
    analysis_settings::{AnalysisChange, AnalysisInventory, AnalysisPreferences, LibraryAnalysis},
};

pub fn analysis_preferences() -> Result<AnalysisPreferences, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::analysis_settings::preferences();
    #[cfg(not(all(windows, feature = "classification-worker")))]
    Err(super::classification::unsupported())
}

pub fn analysis_inventory(kind: LibraryAnalysis) -> Result<AnalysisInventory, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::analysis_settings::inventory(kind);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = kind;
        Err(super::classification::unsupported())
    }
}

pub fn change_analysis(kind: LibraryAnalysis, change: AnalysisChange) -> Result<(), ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::analysis_settings::change(kind, change);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (kind, change);
        Err(super::classification::unsupported())
    }
}
