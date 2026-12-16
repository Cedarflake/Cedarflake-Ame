use crate::domain::ScanError;
use crate::domain::photo_index::PhotoIndexKind;
use crate::ports::photo_index::PhotoAnalyzer;

pub(super) fn analyzer(kind: PhotoIndexKind) -> Result<impl PhotoAnalyzer, ScanError> {
    let models = super::super::classification_model_installation::production::model_storage()?;
    let data = super::super::classification_model_installation::production::application_data()?;
    Ok(crate::adapters::photo_analysis::LocalPhotoAnalyzer::new(
        kind, models, data,
    ))
}

pub(super) fn has_capacity() -> bool {
    let Some(capacity) = crate::adapters::analysis_capacity::current_capacity() else {
        return false;
    };
    const MIN_HEADROOM: u64 = 1536 * 1024 * 1024;
    capacity.available_bytes >= MIN_HEADROOM && capacity.commit_headroom_bytes >= MIN_HEADROOM
}

pub(super) fn area(id: u32) -> Result<crate::domain::photo_place::PhotoPlace, ScanError> {
    crate::adapters::photo_analysis::places::area(id)
}
