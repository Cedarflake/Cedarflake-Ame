use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum QualityIssue {
    SoftFocus,
    Underexposed,
    Overexposed,
    Small,
}

impl QualityIssue {
    pub(crate) fn key(self) -> &'static str {
        match self {
            Self::SoftFocus => "focus",
            Self::Underexposed => "shadows",
            Self::Overexposed => "highlights",
            Self::Small => "size",
        }
    }
}

/// One photo can match more than one issue. Counts share the gallery publication cursor.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PhotoQualityCounts {
    pub soft_focus: u64,
    pub underexposed: u64,
    pub overexposed: u64,
    pub small: u64,
}

impl PhotoQualityCounts {
    pub(crate) fn include(&mut self, reading: &PhotoQuality) {
        self.soft_focus += u64::from(reading.has(QualityIssue::SoftFocus));
        self.underexposed += u64::from(reading.has(QualityIssue::Underexposed));
        self.overexposed += u64::from(reading.has(QualityIssue::Overexposed));
        self.small += u64::from(reading.has(QualityIssue::Small));
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct QualityFilter {
    pub issue: QualityIssue,
    pub cursor: u64,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct PhotoQuality {
    pub width: u32,
    pub height: u32,
    pub detail: Option<u16>,
    pub dark: u16,
    pub bright: u16,
    pub mean: u8,
}

impl PhotoQuality {
    pub(crate) fn valid(self) -> bool {
        self.width > 0
            && self.height > 0
            && self.detail.is_none_or(|d| d <= 1000)
            && u32::from(self.dark) + u32::from(self.bright) <= 1000
    }

    fn pixels(self) -> u64 {
        u64::from(self.width) * u64::from(self.height)
    }

    pub(crate) fn has(self, issue: QualityIssue) -> bool {
        match issue {
            QualityIssue::Small => self.width.min(self.height) < 480 || self.pixels() < 500_000,
            QualityIssue::SoftFocus => self.detail.is_some_and(|value| value < 360),
            QualityIssue::Underexposed => self.dark >= 500 && self.mean < 44,
            QualityIssue::Overexposed => self.bright >= 500 && self.mean > 211,
        }
    }

    pub(crate) fn tags(self) -> String {
        [
            QualityIssue::Small,
            QualityIssue::SoftFocus,
            QualityIssue::Underexposed,
            QualityIssue::Overexposed,
        ]
        .into_iter()
        .filter(|&issue| self.has(issue))
        .map(QualityIssue::key)
        .collect::<Vec<_>>()
        .join(" ")
    }

    fn clipped(self) -> bool {
        self.has(QualityIssue::Underexposed) || self.has(QualityIssue::Overexposed)
    }

    fn rank(self) -> (bool, bool, u16, u64) {
        (
            !self.clipped(),
            !self.has(QualityIssue::SoftFocus),
            self.detail.unwrap_or(0) / 100,
            self.pixels(),
        )
    }

    fn advantage(self, other: Self) -> Option<QualityAdvantage> {
        if !self.clipped() && other.clipped() {
            return Some(QualityAdvantage::Exposure);
        }
        if self.clipped() {
            return None;
        }
        if let (Some(best), Some(next)) = (self.detail, other.detail) {
            if best >= next + 100 {
                return Some(QualityAdvantage::Detail);
            }
            if best + 50 < next {
                return None;
            }
        } else if self.detail.is_none() != other.detail.is_none() {
            return None;
        }
        if u128::from(self.pixels()) * 4 >= u128::from(other.pixels()) * 5
            && !self.has(QualityIssue::SoftFocus)
        {
            return Some(QualityAdvantage::Resolution);
        }
        None
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum QualityAdvantage {
    Exposure,
    Detail,
    Resolution,
}

/// Keep only the leading pair while reading a group, never a page-local winner.
#[derive(Default)]
pub(crate) struct QualityComparison {
    first: Option<(String, PhotoQuality)>,
    next: Option<PhotoQuality>,
}

impl QualityComparison {
    pub fn include(&mut self, id: String, quality: PhotoQuality) {
        if self
            .first
            .as_ref()
            .is_none_or(|(_, best)| quality.rank() > best.rank())
        {
            self.next = self.first.replace((id, quality)).map(|(_, value)| value);
        } else if self
            .next
            .is_none_or(|previous| quality.rank() > previous.rank())
        {
            self.next = Some(quality);
        }
    }

    pub fn recommendation(self) -> Option<(String, QualityAdvantage)> {
        let (id, quality) = self.first?;
        Some((id, quality.advantage(self.next?)?))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn similar_quality_requires_a_measurable_advantage_and_does_not_break_ties() {
        let base = PhotoQuality {
            width: 1200,
            height: 900,
            detail: Some(659),
            dark: 12,
            bright: 10,
            mean: 128,
        };
        let rank = |a, b| {
            let mut state = QualityComparison::default();
            state.include("a".into(), a);
            state.include("b".into(), b);
            state.recommendation()
        };
        assert!(rank(base, base).is_none());
        let tiny = PhotoQuality {
            width: 1,
            height: 1,
            detail: None,
            ..base
        };
        assert!(rank(tiny, tiny).is_none());
        assert!(
            rank(
                base,
                PhotoQuality {
                    detail: Some(670),
                    ..base
                }
            )
            .is_none()
        );
        assert_eq!(
            rank(
                base,
                PhotoQuality {
                    height: 1800,
                    ..base
                }
            ),
            Some(("b".into(), QualityAdvantage::Resolution))
        );
        assert_eq!(
            rank(
                base,
                PhotoQuality {
                    detail: Some(211),
                    width: 2800,
                    ..base
                }
            ),
            Some(("a".into(), QualityAdvantage::Detail))
        );
        assert_eq!(
            rank(
                PhotoQuality {
                    dark: 730,
                    mean: 22,
                    ..base
                },
                base
            ),
            Some(("b".into(), QualityAdvantage::Exposure))
        );
    }
}
