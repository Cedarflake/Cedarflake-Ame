use serde::{Deserialize, Serialize};

pub(crate) const PAGE_SIZE: u32 = 96;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PhotoCoordinates {
    pub latitude_e5: i32,
    pub longitude_e5: i32,
}

impl PhotoCoordinates {
    pub(crate) fn valid(self) -> bool {
        self.latitude_e5.unsigned_abs() <= 9_000_000
            && self.longitude_e5.unsigned_abs() <= 18_000_000
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PhotoPlace {
    pub id: u32,
    pub center: PhotoCoordinates,
    pub english: String,
    pub chinese: String,
    pub japanese: String,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PlaceFilter {
    pub area: PhotoPlace,
    pub cursor: u64,
}

impl PlaceFilter {
    pub(crate) fn valid(&self) -> bool {
        self.cursor <= i64::MAX as u64
            && self.area.center.valid()
            && self.area.id > 0
            && [&self.area.english, &self.area.chinese, &self.area.japanese]
                .iter()
                .all(|name| name.len() <= 256 && !name.chars().any(char::is_control))
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct LocatedPhoto {
    pub coordinates: PhotoCoordinates,
    pub area_id: u32,
}

pub struct PhotoPlaceGroup {
    pub area: PhotoPlace,
    pub files: u64,
    pub cover: crate::domain::AssetLocationView,
}

pub struct PhotoPlacePage {
    pub groups: Vec<PhotoPlaceGroup>,
    pub next_offset: Option<u32>,
}
