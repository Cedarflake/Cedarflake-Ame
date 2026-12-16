use crate::domain::ScanError;
use crate::domain::photo_index::{
    PhotoIndexConfiguration, PhotoIndexKind, PhotoIndexProgress, PhotoText,
};

#[flutter_rust_bridge::frb(opaque)]
pub struct DesktopPhotoIndex {
    #[cfg(all(windows, feature = "classification-worker"))]
    task: crate::application::photo_index::PhotoIndexTask,
}

pub fn photo_index_configuration(
    kind: PhotoIndexKind,
) -> Result<PhotoIndexConfiguration, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::configuration(kind);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = kind;
        Ok(PhotoIndexConfiguration {
            enabled: false,
            bundled: false,
        })
    }
}

pub fn photo_index_needs_download(kind: PhotoIndexKind) -> Result<bool, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::needs_download(kind);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = kind;
        Err(super::classification::unsupported())
    }
}

pub fn start_photo_index(
    kind: PhotoIndexKind,
    activation: crate::domain::photo_index::PhotoIndexActivation,
    retry: bool,
) -> Result<DesktopPhotoIndex, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::PhotoIndexTask::start(kind, activation, retry)
        .map(|task| DesktopPhotoIndex { task });
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (kind, activation, retry);
        Err(super::classification::unsupported())
    }
}

pub fn photo_index_counts(kind: PhotoIndexKind) -> Result<PhotoIndexProgress, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::counts(kind);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = kind;
        Err(super::classification::unsupported())
    }
}
pub fn disable_photo_index(kind: PhotoIndexKind, clear: bool) -> Result<(), ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::disable(kind, clear);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (kind, clear);
        Err(super::classification::unsupported())
    }
}

pub fn load_photo_text(location: String, generation: u64) -> Result<Option<PhotoText>, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::photo_text(&location, generation);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (location, generation);
        Err(super::classification::unsupported())
    }
}

pub fn load_photo_places(
    cursor: u64,
    offset: u32,
) -> Result<crate::domain::photo_place::PhotoPlacePage, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::photo_places(cursor, offset);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (cursor, offset);
        Err(super::classification::unsupported())
    }
}

pub fn load_photo_coordinates(
    location: String,
    generation: u64,
) -> Result<Option<crate::domain::photo_place::PhotoCoordinates>, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::photo_coordinates(&location, generation);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (location, generation);
        Err(super::classification::unsupported())
    }
}

pub fn load_photo_people(
    cursor: u64,
    offset: u32,
) -> Result<crate::domain::photo_people::PhotoPeoplePage, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::people::page(cursor, offset);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (cursor, offset);
        Err(super::classification::unsupported())
    }
}

pub fn rename_photo_person(id: u64, revision: u64, name: String) -> Result<u64, ScanError> {
    #[cfg(all(windows, feature = "classification-worker"))]
    return crate::application::photo_index::people::rename(id, revision, &name);
    #[cfg(not(all(windows, feature = "classification-worker")))]
    {
        let _ = (id, revision, name);
        Err(super::classification::unsupported())
    }
}

impl DesktopPhotoIndex {
    pub fn progress(&self, foreground_busy: bool) -> Result<PhotoIndexProgress, ScanError> {
        #[cfg(all(windows, feature = "classification-worker"))]
        return Ok(self.task.progress(foreground_busy));
        #[cfg(not(all(windows, feature = "classification-worker")))]
        {
            let _ = foreground_busy;
            Err(super::classification::unsupported())
        }
    }
    pub fn prioritize(&self, location: String) -> Result<(), ScanError> {
        #[cfg(all(windows, feature = "classification-worker"))]
        return self.task.prioritize(location);
        #[cfg(not(all(windows, feature = "classification-worker")))]
        {
            let _ = location;
            Err(super::classification::unsupported())
        }
    }
    pub fn close(&self) -> Result<(), ScanError> {
        #[cfg(all(windows, feature = "classification-worker"))]
        return self.task.close();
        #[cfg(not(all(windows, feature = "classification-worker")))]
        Ok(())
    }
}
