use std::collections::{BTreeMap, BTreeSet};

use super::classification::work::{ClassificationDispatchMode, ClassificationDispatchState};
use super::classification::{CategoryId, ClassificationAnalysisSetup, ClassificationRecordId};
use super::classification_catalog::ClassificationCatalogState;
use super::organization::OrganizationAlbumIcon;

mod default_refresh;
mod terms;
pub use default_refresh::ClassificationDefaultsRefresh;
pub use terms::ClassificationTermChange;
mod terms_reset;
pub use terms_reset::ClassificationTermsReset;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClassificationConfigurationAction {
    Save,
    Enable,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClassificationControlAction {
    Pause,
    Continue,
    Disable,
    Stop,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationCategoryInput {
    pub id: String,
    pub label: String,
    pub descriptions: Vec<String>,
    pub icon: Option<OrganizationAlbumIcon>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationCategory {
    pub id: String,
    pub label: String,
    pub descriptions: Vec<String>,
    pub default_label: Option<String>,
    pub icon: Option<OrganizationAlbumIcon>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationTerm {
    pub category: ClassificationCategoryInput,
    pub default_category: Option<ClassificationCategoryInput>,
    pub is_custom: bool,
    pub is_configured: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationSettings {
    pub revision: u64,
    pub dispatch_revision: u64,
    pub mode: ClassificationDispatchMode,
    pub categories: Vec<ClassificationCategory>,
    pub run_id: Option<String>,
    pub installation_selected: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ClassificationConfigurationSnapshot {
    pub catalog: ClassificationCatalogState,
    pub dispatch: ClassificationDispatchState,
    pub icons: BTreeMap<CategoryId, OrganizationAlbumIcon>,
}

pub struct ClassificationNavigationSnapshot {
    pub configuration: ClassificationConfigurationSnapshot,
    pub populated_categories: BTreeSet<CategoryId>,
}

pub struct ClassificationConfigurationChange {
    pub operation_id: ClassificationRecordId,
    pub expected_catalog_revision: u64,
    pub expected_dispatch_revision: u64,
    pub setup: ClassificationAnalysisSetup,
    pub action: ClassificationConfigurationAction,
}
