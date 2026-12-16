use crate::domain::ScanError;
use crate::domain::organization::normalize_album_name;
use crate::domain::rule_album::{RuleAlbum, RuleAlbumCriteria, RuleAlbumKey};
use crate::ports::rule_album::RuleAlbums;

fn albums() -> Result<impl RuleAlbums, ScanError> {
    super::organization::open_catalog()
}

pub(crate) fn list(before: Option<u64>) -> Result<Vec<RuleAlbum>, ScanError> {
    albums()?.list(before)
}

pub(crate) fn resolve(key: RuleAlbumKey) -> Result<RuleAlbumCriteria, ScanError> {
    albums()?.resolve(&key)
}

pub(crate) fn save(
    previous: Option<RuleAlbumKey>,
    name: String,
    mut criteria: RuleAlbumCriteria,
) -> Result<RuleAlbum, ScanError> {
    let name = normalize_album_name(&name)?;
    criteria.query.metadata_filter.normalize();
    criteria.validate()?;
    albums()?.save(previous.as_ref(), &name, &criteria)
}

pub(crate) fn remove(key: RuleAlbumKey) -> Result<(), ScanError> {
    albums()?.remove(&key)
}
