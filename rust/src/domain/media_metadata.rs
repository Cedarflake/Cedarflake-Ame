use super::ScanError;

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct CameraMetadata {
    pub make: Option<String>,
    pub model: Option<String>,
}

pub(crate) const MAX_CAMERA_FIELD_BYTES: usize = 128;

impl CameraMetadata {
    pub(crate) fn validate(&self) -> Result<(), ScanError> {
        for value in [&self.make, &self.model].into_iter().flatten() {
            if !valid_field(value) {
                return Err(ScanError::new(
                    "camera_metadata_invalid",
                    "Camera metadata must contain bounded, normalized text",
                ));
            }
        }
        Ok(())
    }
}

#[derive(Clone, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PhotoMetadataEdit {
    pub strip_private: bool,
    pub capture_time: Option<String>,
    pub shift_minutes: Option<i32>,
    pub camera_make: Option<String>,
    pub camera_model: Option<String>,
    pub artist: Option<String>,
}

impl PhotoMetadataEdit {
    pub(crate) fn validate_for(
        &self,
        action: super::file_operations::FileAction,
    ) -> Result<(), ScanError> {
        let has_fields = self.capture_time.is_some()
            || self.shift_minutes.is_some()
            || self.camera_make.is_some()
            || self.camera_model.is_some()
            || self.artist.is_some();
        if !matches!(
            action,
            super::file_operations::FileAction::Copy
                | super::file_operations::FileAction::UpdateMetadata
        ) || self.strip_private == has_fields
            || self.capture_time.is_some() && self.shift_minutes.is_some()
            || self.shift_minutes == Some(0)
            || self
                .capture_time
                .as_deref()
                .is_some_and(|stamp| !valid_wall_time(stamp))
            || [&self.camera_make, &self.camera_model, &self.artist]
                .into_iter()
                .flatten()
                .any(|value| !valid_field(value))
        {
            return Err(ScanError::new(
                "file_metadata_edit_invalid",
                "Review the requested metadata changes",
            ));
        }
        Ok(())
    }
}

fn valid_field(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= MAX_CAMERA_FIELD_BYTES
        && value.trim() == value
        && !value.chars().any(char::is_control)
}

fn valid_wall_time(value: &str) -> bool {
    let bytes = value.as_bytes();
    bytes.len() == 19
        && value.is_ascii()
        && super::gallery_metadata_filter::valid_date(&value[..10])
        && bytes[10] == b'T'
        && bytes[13] == b':'
        && bytes[16] == b':'
        && [&value[11..13], &value[14..16], &value[17..19]]
            .into_iter()
            .zip([23, 59, 59])
            .all(|(part, max)| {
                part.bytes().all(|b| b.is_ascii_digit())
                    && part.parse::<u8>().is_ok_and(|n| n <= max)
            })
}
