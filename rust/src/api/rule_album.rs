use crate::application::rule_album;
use crate::domain::ScanError;
use crate::domain::rule_album::{RuleAlbum, RuleAlbumCriteria, RuleAlbumKey};

pub fn list_rule_albums(before: Option<u64>) -> Result<Vec<RuleAlbum>, ScanError> {
    rule_album::list(before)
}
pub fn resolve_rule_album(key: RuleAlbumKey) -> Result<RuleAlbumCriteria, ScanError> {
    rule_album::resolve(key)
}
pub fn save_rule_album(
    previous: Option<RuleAlbumKey>,
    name: String,
    criteria: RuleAlbumCriteria,
) -> Result<RuleAlbum, ScanError> {
    rule_album::save(previous, name, criteria)
}
pub fn remove_rule_album(key: RuleAlbumKey) -> Result<(), ScanError> {
    rule_album::remove(key)
}
