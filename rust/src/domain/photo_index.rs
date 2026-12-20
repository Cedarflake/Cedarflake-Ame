use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PhotoIndexActivation {
    Resume,
    Enable,
    DownloadAndEnable,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum PhotoIndexKind {
    Text,
    Quality,
    Places,
    People,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct IndexPolicy {
    pub kind: PhotoIndexKind,
    pub enabled_by_default: bool,
    pub bundled: bool,
}

#[derive(Clone, Copy, Debug)]
pub struct PhotoIndexConfiguration {
    pub enabled: bool,
    pub bundled: bool,
}

impl PhotoIndexKind {
    pub(crate) fn policy(self, installed: bool) -> IndexPolicy {
        IndexPolicy {
            kind: self,
            enabled_by_default: installed,
            bundled: installed && self.uses_model(),
        }
    }

    pub(crate) fn uses_model(self) -> bool {
        matches!(self, Self::Text | Self::People)
    }

    pub(crate) fn key(self) -> &'static str {
        match self {
            Self::Text => "text",
            Self::Quality => "quality",
            Self::Places => "places",
            Self::People => "people",
        }
    }

    pub(crate) fn pipeline(self) -> &'static str {
        match self {
            Self::People => "yunet-8f2383e4-sface-2b0e941e-cos50-gap04-v1",
            Self::Quality => "detail768-box9-clip20-s480-v1",
            Self::Places => "exif-gps-ne512-35km-grid01-v1",
            Self::Text => "ppocr5-mobile-4d97c44a-5825fc7e-db960-ctc-v1",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PhotoIndexStage {
    Preparing,
    Downloading,
    Reading,
    Waiting,
    Finished,
    Cancelled,
    Failed,
}

#[derive(Clone, Debug)]
pub struct PhotoIndexProgress {
    pub stage: PhotoIndexStage,
    pub completed: u64,
    pub skipped: u64,
    pub total: u64,
    pub cursor: u64,
    pub has_records: bool,
    pub quality_counts: Option<super::photo_quality::PhotoQualityCounts>,
    pub downloaded_bytes: u64,
    pub package_bytes: u64,
    pub issue: Option<String>,
}

impl Default for PhotoIndexProgress {
    fn default() -> Self {
        Self {
            stage: PhotoIndexStage::Preparing,
            completed: 0,
            skipped: 0,
            total: 0,
            cursor: 0,
            has_records: false,
            quality_counts: None,
            downloaded_bytes: 0,
            package_bytes: 0,
            issue: None,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct PhotoTextLine {
    pub text: String,
    /// Interior boundaries between Unicode scalars on the reading axis, scaled to 0..65535.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub cuts: Vec<u16>,
    #[serde(default)]
    pub vertical: bool,
    pub confidence: f32,
    pub left: f32,
    pub top: f32,
    pub right: f32,
    pub bottom: f32,
}

impl PhotoTextLine {
    pub(crate) fn valid(&self) -> bool {
        !self.text.trim().is_empty()
            && self.text.len() <= 2048
            && (self.cuts.is_empty()
                || (self.cuts.len() + 1 == self.text.chars().count()
                    && self.cuts.first() != Some(&0)
                    && self.cuts.last() != Some(&u16::MAX)
                    && self.cuts.windows(2).all(|pair| pair[0] < pair[1])))
            && !self.text.chars().any(char::is_control)
            && [
                self.left,
                self.top,
                self.right,
                self.bottom,
                self.confidence,
            ]
            .iter()
            .all(|v| (0.0..=1.0).contains(v))
            && self.left < self.right
            && self.top < self.bottom
    }
}

#[derive(Clone, Debug)]
pub struct PhotoText {
    pub lines: Vec<PhotoTextLine>,
    pub issue: Option<String>,
}

pub(crate) struct IndexKey {
    pub position: i64,
    pub location_id: String,
}

#[derive(Debug, Serialize, Deserialize)]
pub(crate) enum PhotoObservation {
    Text(Vec<PhotoTextLine>),
    People(Vec<super::photo_people::FaceEvidence>),
    Location(Option<super::photo_place::LocatedPhoto>),
    Quality(super::photo_quality::PhotoQuality),
}

impl PhotoObservation {
    pub(crate) fn kind(&self) -> PhotoIndexKind {
        match self {
            Self::Text(_) => PhotoIndexKind::Text,
            Self::People(_) => PhotoIndexKind::People,
            Self::Location(_) => PhotoIndexKind::Places,
            Self::Quality(_) => PhotoIndexKind::Quality,
        }
    }

    pub(crate) fn valid(&self) -> bool {
        match self {
            Self::People(faces) => {
                faces.len() <= super::photo_people::MAX_FACES
                    && faces.iter().all(|face| face.valid())
            }
            Self::Quality(value) => value.valid(),
            Self::Location(point) => point.is_none_or(|p| p.area_id > 0 && p.coordinates.valid()),
            Self::Text(lines) => {
                lines.len() <= 128
                    && lines.iter().all(PhotoTextLine::valid)
                    && lines.iter().map(|line| line.text.len()).sum::<usize>() <= 32768
            }
        }
    }

    pub(crate) fn search_text(&self) -> String {
        match self {
            Self::People(_) => String::new(),
            Self::Quality(value) => value.tags(),
            Self::Location(point) => point.map(|p| p.area_id.to_string()).unwrap_or_default(),
            Self::Text(lines) => lines
                .iter()
                .map(|line| line.text.as_str())
                .collect::<Vec<_>>()
                .join(" ")
                .to_lowercase(),
        }
    }
}
