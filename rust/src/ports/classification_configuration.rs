use std::collections::BTreeMap;

use crate::domain::ScanError;
use crate::domain::classification::CategoryId;
use crate::domain::classification_configuration::{
    ClassificationConfigurationChange, ClassificationConfigurationSnapshot,
    ClassificationDefaultsRefresh, ClassificationNavigationSnapshot, ClassificationTermChange,
    ClassificationTermsReset,
};
use crate::domain::organization::OrganizationAlbumIcon;

mod maintenance;
pub use maintenance::{
    CategoryCatalogRepository, CategoryCoverageRepository, CategoryExpansionRepository,
    CategoryMergeRepository, CategoryRetirementRepository,
};

pub trait ClassificationConfigurationRepository {
    fn load_classification_configuration(
        &self,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError>;

    fn save_classification_configuration(
        &mut self,
        change: &ClassificationConfigurationChange,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError>;
}

pub trait ClassificationNavigationRepository {
    fn load_classification_navigation(&self)
    -> Result<ClassificationNavigationSnapshot, ScanError>;
}

pub trait ClassificationDefaultsRepository {
    fn refresh_classification_defaults(
        &mut self,
        change: &ClassificationDefaultsRefresh,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError>;
}

pub trait ClassificationTermRepository {
    fn load_classification_term_icons(
        &self,
        categories: &[CategoryId],
    ) -> Result<BTreeMap<CategoryId, OrganizationAlbumIcon>, ScanError>;

    fn save_classification_term(
        &mut self,
        change: &ClassificationTermChange,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError>;

    fn reset_all_classification_terms(
        &mut self,
        change: &ClassificationTermsReset,
    ) -> Result<ClassificationConfigurationSnapshot, ScanError>;
}
