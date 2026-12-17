#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LibraryAnalysis {
    Exact,
    Similar,
    Smart,
    Search,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct AnalysisPreferences {
    pub exact: bool,
    pub similar: bool,
    pub smart: bool,
    pub search: bool,
}

impl Default for AnalysisPreferences {
    fn default() -> Self {
        Self {
            exact: true,
            similar: true,
            smart: true,
            search: true,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct AnalysisInventory {
    pub count: u64,
    pub has_records: bool,
}
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AnalysisChange {
    Enable,
    Disable,
    Clear,
}
