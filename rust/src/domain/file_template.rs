use super::ScanError;
use super::file_operation_exports::FileOrganizationRule as Rule;
use super::gallery_metadata_filter::valid_date;
use std::path::Path;

pub(crate) const MAX_DEPTH: usize = 8;
const MAX_DIGITS: usize = 8;
const MAX_PATTERN_BYTES: usize = 2048;

pub(crate) fn supported_name(name: &str) -> bool {
    let stem = name
        .split('.')
        .next()
        .unwrap_or_default()
        .trim_end_matches(' ')
        .to_ascii_uppercase();
    let device = matches!(
        stem.as_str(),
        "CON" | "PRN" | "AUX" | "NUL" | "CONIN$" | "CONOUT$"
    ) || ["COM", "LPT"].iter().any(|prefix| {
        stem.strip_prefix(prefix).is_some_and(|number| {
            matches!(
                number,
                "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" | "¹" | "²" | "³"
            )
        })
    });
    !(name.is_empty()
        || name.encode_utf16().count() > 255
        || name.ends_with(['.', ' '])
        || name
            .chars()
            .any(|value| value < ' ' || "<>:\"/\\|?*".contains(value))
        || device)
}

#[derive(Debug)]
pub struct FileTemplate {
    parts: Vec<Vec<Part>>,
    pub(crate) rename: bool,
}

#[derive(Debug)]
enum Part {
    Text(String),
    Year,
    Month,
    Day,
    Number(usize),
    Letters(u8),
    Stem,
    Folder(Rule),
}

pub(crate) fn invalid() -> ScanError {
    ScanError::new(
        "file_template_invalid",
        "Invalid template or Windows path component",
    )
}

pub(crate) fn unavailable() -> ScanError {
    ScanError::new(
        "file_template_missing",
        "The template needs an unavailable date, folder, album or category",
    )
}

impl FileTemplate {
    pub(crate) fn parse(text: &str, rename: bool) -> Result<Self, ScanError> {
        if text.is_empty() || text.len() > MAX_PATTERN_BYTES {
            return Err(invalid());
        }
        let parts = text
            .split(['/', '\\'])
            .map(parse_component)
            .collect::<Result<Vec<_>, _>>()?;
        if parts.len() > MAX_DEPTH
            || (rename
                && (parts.len() != 1
                    || !parts.iter().flatten().any(|part| {
                        matches!(part, Part::Number(_) | Part::Letters(_) | Part::Stem)
                    })))
        {
            return Err(invalid());
        }
        Ok(Self { parts, rename })
    }

    pub(crate) fn render(
        &self,
        original: &str,
        ordinal: u64,
        gallery_date: Option<&str>,
        mut folder: impl FnMut(Rule) -> Result<String, ScanError>,
    ) -> Result<Vec<String>, ScanError> {
        let file = Path::new(original);
        let stem = file
            .file_stem()
            .and_then(|s| s.to_str())
            .ok_or_else(invalid)?;
        let date = || {
            gallery_date
                .and_then(|s| s.get(..10))
                .filter(|s| valid_date(s))
                .ok_or_else(unavailable)
        };
        let mut result = Vec::with_capacity(self.parts.len() + 1);
        for parts in &self.parts {
            let mut value = String::new();
            for part in parts {
                match part {
                    Part::Text(text) => value.push_str(text),
                    Part::Year => value.push_str(&date()?[..4]),
                    Part::Month => value.push_str(&date()?[5..7]),
                    Part::Day => value.push_str(&date()?[8..10]),
                    Part::Number(width) => value.push_str(&format!("{ordinal:0width$}")),
                    Part::Letters(base) => value.push_str(&letters(ordinal, *base)?),
                    Part::Stem => value.push_str(stem),
                    Part::Folder(rule) => value.push_str(&folder(*rule)?),
                }
                if value.len() > 1020 {
                    return Err(invalid());
                }
            }
            // A bare alphabetic sequence eventually reaches DOS device names.
            if matches!(parts.as_slice(), [Part::Letters(_)]) && !supported_name(&value) {
                value.push('_');
            }
            if self.rename
                && let Some(extension) = file.extension().and_then(|s| s.to_str())
            {
                value.push('.');
                value.push_str(extension);
            }
            if !supported_name(&value) {
                return Err(invalid());
            }
            result.push(value);
        }
        if !self.rename {
            if !supported_name(original) {
                return Err(invalid());
            }
            result.push(original.to_owned());
        }
        Ok(result)
    }
}

fn letters(mut ordinal: u64, base: u8) -> Result<String, ScanError> {
    if ordinal == 0 {
        return Err(invalid());
    }
    let mut digits = Vec::with_capacity(14);
    while ordinal > 0 {
        ordinal -= 1;
        digits.push(char::from(base + (ordinal % 26) as u8));
        ordinal /= 26;
    }
    Ok(digits.into_iter().rev().collect())
}

fn parse_component(mut text: &str) -> Result<Vec<Part>, ScanError> {
    if text.is_empty() {
        return Err(invalid());
    }
    let mut parts = Vec::new();
    while !text.is_empty() {
        let (literal, next) = text.split_at(text.find('[').unwrap_or(text.len()));
        if literal.contains(']') {
            return Err(invalid());
        }
        if !literal.is_empty() {
            parts.push(Part::Text(literal.to_owned()));
        }
        if next.is_empty() {
            break;
        }
        let (token, rest) = next[1..].split_once(']').ok_or_else(invalid)?;
        parts.push(match token {
            "YYYY" => Part::Year,
            "MM" => Part::Month,
            "DD" => Part::Day,
            "name" => Part::Stem,
            "abc" => Part::Letters(b'a'),
            "ABC" => Part::Letters(b'A'),
            "source" => Part::Folder(Rule::Source),
            "album" => Part::Folder(Rule::Album),
            "category" => Part::Folder(Rule::Category),
            s if (1..=MAX_DIGITS).contains(&s.len()) && s.bytes().all(|b| b == b'N') => {
                Part::Number(s.len())
            }
            _ => return Err(invalid()),
        });
        if parts.len() > 48 {
            return Err(invalid());
        }
        text = rest;
    }
    Ok(parts)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn editor_contract_accepts_the_same_fields_and_boundaries() {
        let contract: serde_json::Value = serde_json::from_str(include_str!(
            "../../test_support/file_template_contract.json"
        ))
        .unwrap();
        for (key, renames) in [("folderFields", false), ("nameFields", true)] {
            for field in contract[key].as_array().unwrap() {
                let token = field.as_str().unwrap();
                assert!(FileTemplate::parse(token, false).is_ok(), "{token}");
                assert_eq!(FileTemplate::parse(token, true).is_ok(), renames, "{token}");
            }
        }
        let levels = contract["maxLevels"].as_u64().unwrap() as usize;
        let digits = contract["maxDigits"].as_u64().unwrap() as usize;
        let bytes = contract["maxBytes"].as_u64().unwrap() as usize;
        let deepest = vec!["[YYYY]"; levels].join("/");
        assert!(FileTemplate::parse(&deepest, false).is_ok());
        assert!(FileTemplate::parse(&format!("{deepest}/x"), false).is_err());
        assert!(FileTemplate::parse(&format!("[{}]", "N".repeat(digits)), true).is_ok());
        assert!(FileTemplate::parse(&format!("[{}]", "N".repeat(digits + 1)), true).is_err());
        let full = "é".repeat(bytes / 2);
        assert!(FileTemplate::parse(&full, false).is_ok());
        assert!(FileTemplate::parse(&format!("{full}x"), false).is_err());
    }

    #[test]
    fn resolves_components_without_interpreting_inserted_text_as_paths_or_tokens() {
        let export = FileTemplate::parse("[source]/[album]/[YYYY]/[MM]-[DD]", false).unwrap();
        let output = export
            .render("空.間.PNG", 4, Some("2024-02-29T11:00:00"), |rule| {
                Ok(if rule == Rule::Source { "[NN]" } else { "旅" }.into())
            })
            .unwrap();
        assert_eq!(output, ["[NN]", "旅", "2024", "02-29", "空.間.PNG"]);
        assert!(
            export
                .render("x.png", 1, Some("2024-10-02"), |_| Ok(r"..\other".into()))
                .is_err()
        );
        assert!(
            export
                .render("x.png", 1, Some("2023-02-29"), |_| Ok("ok".into()))
                .is_err()
        );
        let names = FileTemplate::parse("旅 [NNN] [name]", true).unwrap();
        for (ordinal, name) in [(4, "旅 004 空.間.PNG"), (1001, "旅 1001 空.間.PNG")] {
            assert_eq!(
                names
                    .render("空.間.PNG", ordinal, None, |_| Err(unavailable()))
                    .unwrap(),
                [name]
            );
        }
    }

    #[test]
    fn file_template_letters_use_the_frozen_one_based_ordinal() {
        let names = FileTemplate::parse("旅_[abc]-[ABC]", true).unwrap();
        for (ordinal, expected) in [
            (1, "a"),
            (26, "z"),
            (27, "aa"),
            (52, "az"),
            (53, "ba"),
            (702, "zz"),
            (703, "aaa"),
        ] {
            assert_eq!(
                names
                    .render("x.jpg", ordinal, None, |_| Err(unavailable()))
                    .unwrap(),
                [format!(
                    "旅_{expected}-{}.jpg",
                    expected.to_ascii_uppercase()
                )]
            );
        }
        let folder = FileTemplate::parse("[YYYY]/[ABC]", false).unwrap();
        assert_eq!(
            folder
                .render(
                    "x.jpg",
                    3 * 676 + 15 * 26 + 14,
                    Some("2025-12-01"),
                    |_| Err(unavailable())
                )
                .unwrap(),
            ["2025", "CON_", "x.jpg"]
        );
        assert!(
            names
                .render("x.jpg", 0, None, |_| Err(unavailable()))
                .is_err()
        );
    }

    #[test]
    fn rejects_unknown_fields_traversal_and_reserved_names() {
        for text in [
            "",
            "[bad]",
            "[]",
            "[name",
            "[NN]x]",
            "a//b",
            "a/b/c/d/e/f/g/h/i",
        ] {
            assert!(FileTemplate::parse(text, false).is_err());
        }
        for text in ["[YYYY]", "[name]/[NN]", r"..\[name]"] {
            assert!(FileTemplate::parse(text, true).is_err());
        }
        for text in [
            "..", "CON .png", "a:b", "LPT¹", "photo.", "a?b", "a|b", "NUL", " folder ",
        ] {
            let template = FileTemplate::parse(text, false).unwrap();
            assert!(
                template
                    .render("ok.jpg", 1, None, |_| Err(unavailable()))
                    .is_err()
            );
        }
    }
}
