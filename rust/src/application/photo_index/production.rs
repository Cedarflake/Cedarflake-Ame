use super::super::classification_model_installation::production::{
    application_data, model_storage,
};
use crate::domain::ScanError;
use crate::domain::photo_index::{IndexPolicy, PhotoIndexKind};
use crate::ports::photo_index::{PhotoAnalyzer, PhotoIndexResources};

fn resources() -> impl PhotoIndexResources {
    crate::adapters::photo_analysis::LocalPhotoResources
}

pub(super) fn policy(kind: PhotoIndexKind) -> Result<IndexPolicy, ScanError> {
    if matches!(kind, PhotoIndexKind::Places | PhotoIndexKind::Quality) {
        return Ok(kind.policy(false));
    }
    Ok(kind.policy(resources().bundled(&application_data()?)?))
}

pub(crate) fn needs_download(kind: PhotoIndexKind) -> Result<bool, ScanError> {
    if !matches!(kind, PhotoIndexKind::Text | PhotoIndexKind::People) || policy(kind)?.bundled {
        return Ok(false);
    }
    resources().needs_download(kind, &model_storage()?)
}

pub(super) fn analyzer(policy: IndexPolicy) -> Result<impl PhotoAnalyzer, ScanError> {
    let data = application_data()?;
    let models = if policy.bundled {
        data.join("classification-models")
    } else {
        model_storage()?
    };
    Ok(resources().analyzer(policy, models, data))
}

pub(super) fn has_capacity() -> bool {
    let Some(capacity) = crate::adapters::analysis_capacity::current_capacity() else {
        return false;
    };
    const MIN_HEADROOM: u64 = 1536 * 1024 * 1024;
    capacity.available_bytes >= MIN_HEADROOM && capacity.commit_headroom_bytes >= MIN_HEADROOM
}

pub(super) fn area(id: u32) -> Result<crate::domain::photo_place::PhotoPlace, ScanError> {
    resources().area(id)
}
