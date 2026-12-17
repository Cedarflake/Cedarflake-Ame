use crate::domain::{DiscoveredFile, FileIdentityEvidence, MediaInspection, ScanError};

pub(crate) trait ViewerDirectory {
    fn inspect_image(
        &self,
        name: &str,
        max_size: u64,
    ) -> Result<(DiscoveredFile, MediaInspection, FileIdentityEvidence), ScanError>;

    fn visit_viewer_neighbors(&self, visit: impl FnMut(String)) -> Result<(), ScanError>;
}
