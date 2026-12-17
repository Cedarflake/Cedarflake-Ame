use crate::domain::{
    ScanError,
    rule_album::{RuleAlbum, RuleAlbumCriteria, RuleAlbumKey},
};

pub(crate) trait RuleAlbums {
    fn list(&self, before: Option<u64>) -> Result<Vec<RuleAlbum>, ScanError>;
    fn resolve(&self, key: &RuleAlbumKey) -> Result<RuleAlbumCriteria, ScanError>;
    fn save(
        &mut self,
        previous: Option<&RuleAlbumKey>,
        name: &str,
        criteria: &RuleAlbumCriteria,
    ) -> Result<RuleAlbum, ScanError>;
    fn remove(&mut self, key: &RuleAlbumKey) -> Result<(), ScanError>;
}
