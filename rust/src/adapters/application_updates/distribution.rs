use crate::adapters::windows_package_identity::{STORE_PACKAGE_FAMILY, current_package_family};
use crate::domain::application_update::{ApplicationUpdateError, ApplicationUpdateFailureCode};
use crate::ports::application_updates::ApplicationUpdateSource;

use super::{WindowsApplicationUpdates, store::StoreApplicationUpdates};

pub(crate) fn open(
    version: String,
    build: u64,
) -> Result<Box<dyn ApplicationUpdateSource>, ApplicationUpdateError> {
    let family = current_package_family().map_err(identity_error)?;
    select(family.as_deref(), || {
        Ok(Box::new(WindowsApplicationUpdates::new(version, build)?))
    })
}

fn select(
    family: Option<&str>,
    direct: impl FnOnce() -> Result<Box<dyn ApplicationUpdateSource>, ApplicationUpdateError>,
) -> Result<Box<dyn ApplicationUpdateSource>, ApplicationUpdateError> {
    if store_distribution(family)? {
        Ok(Box::new(StoreApplicationUpdates))
    } else {
        direct()
    }
}

fn store_distribution(family: Option<&str>) -> Result<bool, ApplicationUpdateError> {
    match family {
        None => Ok(false),
        Some(STORE_PACKAGE_FAMILY) => Ok(true),
        Some(_) => Err(identity_error("Unrecognized application package family")),
    }
}

#[cfg(feature = "classification-worker")]
pub(crate) fn bundled_models(data: &std::path::Path) -> Result<bool, crate::domain::ScanError> {
    use crate::domain::ScanError;
    let unavailable = || {
        ScanError::new(
            "photo_model_directory",
            "Cannot check the application package",
        )
    };
    let family = current_package_family().map_err(|_| unavailable())?;
    if store_distribution(family.as_deref()).map_err(|_| unavailable())? {
        return Ok(true);
    }
    if super::PortableInstallation::locate()
        .map_err(|_| unavailable())?
        .is_some()
    {
        return Ok(false);
    }
    let app = data.parent().ok_or_else(unavailable)?;
    // A damaged installed payload must never turn into an automatic download.
    Ok(data
        .join("classification-models")
        .try_exists()
        .map_err(|_| unavailable())?
        || (!cfg!(debug_assertions) && app.join(super::handoff::HELPER).is_file()))
}

pub(crate) fn startup() -> Result<(), ApplicationUpdateError> {
    if current_package_family().map_err(identity_error)?.is_none() {
        super::portable::startup();
    }
    Ok(())
}

fn identity_error(error: impl std::fmt::Display) -> ApplicationUpdateError {
    ApplicationUpdateError::new(
        ApplicationUpdateFailureCode::Unavailable,
        format!("Package identity: {error}"),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::application_update::{ApplicationUpdateChannel, ApplicationUpdateDelivery};

    #[test]
    fn packaged_execution_never_constructs_the_direct_updater() {
        let store = select(Some(STORE_PACKAGE_FAMILY), || {
            panic!("Direct updater constructed")
        })
        .unwrap();
        assert_eq!(store.delivery(), ApplicationUpdateDelivery::MicrosoftStore);
        assert!(store.take_result().unwrap().is_none());
        assert!(store.check(ApplicationUpdateChannel::Preview).is_err());
        assert!(
            select(Some("Other.Application_unknown"), || panic!(
                "Direct updater constructed"
            ))
            .is_err()
        );
    }

    #[test]
    fn unpackaged_execution_retains_the_direct_factory_result() {
        let result = select(None, || Err(identity_error("direct factory reached")));
        assert_eq!(
            result.err().unwrap().diagnostic,
            "Package identity: direct factory reached"
        );
    }
}
