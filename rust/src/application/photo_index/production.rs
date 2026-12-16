use super::super::classification_model_installation::production::{
    application_data, model_storage,
};
use crate::domain::ScanError;
use crate::domain::photo_index::{IndexPolicy, PhotoIndexKind};
use crate::ports::photo_index::PhotoAnalyzer;
use std::path::Path;

pub(super) fn policy(kind: PhotoIndexKind) -> Result<IndexPolicy, ScanError> {
    if matches!(kind, PhotoIndexKind::Places | PhotoIndexKind::Quality) {
        return Ok(kind.policy(false));
    }
    Ok(kind.policy(installed_models(&application_data()?)?))
}

fn installed_models(data: &Path) -> Result<bool, ScanError> {
    use crate::adapters::windows_package_identity::{STORE_PACKAGE_FAMILY, current_package_family};
    let unavailable = |_| {
        ScanError::new(
            "photo_model_directory",
            "Cannot check the application package",
        )
    };
    if current_package_family().map_err(unavailable)?.as_deref() == Some(STORE_PACKAGE_FAMILY) {
        return Ok(true);
    }
    let app = data
        .parent()
        .ok_or_else(|| ScanError::new("photo_model_directory", "Missing application folder"))?;
    if app.ends_with("current")
        && app
            .parent()
            .is_some_and(|root| root.join(".portable").is_file())
    {
        return Ok(false);
    }
    // An installed build must not start a managed download if its entire payload was removed.
    Ok(data
        .join("classification-models")
        .try_exists()
        .map_err(unavailable)?
        || (!cfg!(debug_assertions) && app.join("cedarflake_ame_update.exe").is_file()))
}

pub(crate) fn needs_download(kind: PhotoIndexKind) -> Result<bool, ScanError> {
    if !matches!(kind, PhotoIndexKind::Text | PhotoIndexKind::People) || policy(kind)?.bundled {
        return Ok(false);
    }
    crate::adapters::classification_runtime::vision::VisionSession::needs_download(
        kind,
        &model_storage()?,
    )
}

pub(super) fn analyzer(policy: IndexPolicy) -> Result<impl PhotoAnalyzer, ScanError> {
    let data = application_data()?;
    let models = if policy.bundled {
        data.join("classification-models")
    } else {
        model_storage()?
    };
    Ok(crate::adapters::photo_analysis::LocalPhotoAnalyzer::new(
        policy, models, data,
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
