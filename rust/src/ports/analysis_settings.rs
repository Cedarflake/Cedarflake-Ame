use crate::domain::ScanError;
use crate::domain::analysis_settings::{AnalysisInventory, AnalysisPreferences, LibraryAnalysis};

pub(crate) trait LibraryAnalysisSettings {
    fn analysis_preferences(&self) -> Result<AnalysisPreferences, ScanError>;
    fn inventory(&self, kind: LibraryAnalysis) -> Result<AnalysisInventory, ScanError>;
    fn set_analysis(
        &mut self,
        kind: LibraryAnalysis,
        enabled: bool,
        clear: bool,
    ) -> Result<(), ScanError>;
}
