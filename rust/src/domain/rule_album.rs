use super::organization::validate_identifier;
use super::{GalleryCollection, GalleryQuery, ScanError};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RuleAlbumKey {
    pub id: u64,
    pub revision: u64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RuleAlbum {
    pub key: RuleAlbumKey,
    pub name: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RuleAlbumCriteria {
    pub query: GalleryQuery,
    pub description: Option<String>,
}

impl RuleAlbumCriteria {
    pub(crate) fn validate(&self) -> Result<(), ScanError> {
        let query = &self.query;
        if query.organization_queue.is_some()
            || query.new_since_admission.is_some()
            || query.semantic_results.is_some()
            || matches!(
                query.collection,
                GalleryCollection::OnThisDay { .. } | GalleryCollection::Person { .. }
            )
        {
            return Err(invalid());
        }
        if let Some(text) = &self.description
            && (text.trim().is_empty()
                || text.chars().count() > 512
                || text.chars().any(char::is_control)
                || !query.search_text.is_empty())
        {
            return Err(invalid());
        }
        if let Some(root) = &query.root_id {
            validate_identifier(root)?;
        }
        if let GalleryCollection::Album { album_id } = &query.collection {
            validate_identifier(album_id)?;
        }
        query.metadata_filter.validate()
    }
}

pub(crate) fn invalid() -> ScanError {
    ScanError::new(
        "rule_album_invalid",
        "This search cannot be saved as a rule album",
    )
}

pub(crate) fn stale() -> ScanError {
    ScanError::new(
        "rule_album_changed",
        "The rule album changed since it was opened",
    )
}
