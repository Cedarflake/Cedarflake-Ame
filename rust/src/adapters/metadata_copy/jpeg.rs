use img_parts::jpeg::{Jpeg, markers};
use img_parts::{Bytes, ImageEXIF};

use crate::domain::media_metadata::PhotoMetadataEdit;

use super::{EditResult, fields, invalid, unsupported};

// img-parts preserves everything from the start of scan. Never pass another
// metadata block, embedded photo or trailer through that opaque region.
fn single_photo(data: &[u8], jpeg: &Jpeg) -> bool {
    let Some(last) = jpeg.segments().last() else {
        return false;
    };
    let Some(start) = data.len().checked_sub(last.len_with_entropy() - last.len()) else {
        return false;
    };
    last.marker() == markers::SOS
        && last.has_entropy()
        && jpeg.dimensions().is_some()
        && data[start..]
            .strip_suffix(&[0xff, markers::EOI])
            .is_some_and(|body| {
                !body.is_empty()
                    && !body.split(|b| *b == 0xff).skip(1).any(|block| {
                        matches!(
                            block.first().copied(),
                            Some(markers::SOI | markers::EOI | 0xe0..=0xfe)
                        )
                    })
            })
}

pub(super) fn edit(data: Bytes, edit: &PhotoMetadataEdit) -> EditResult<Vec<Bytes>> {
    // Put a ceiling on the parser's segment table, including malformed headers.
    let markers = data
        .split(|b| *b == 0xff)
        .skip(1)
        .filter(|part| matches!(part.first().copied(), Some(0x01..=0xcf | 0xd8..=0xfe)))
        .take(16385)
        .count();
    if markers > 16384 {
        return Err(unsupported());
    }
    let mut jpeg = Jpeg::from_bytes(data.clone()).map_err(|_| invalid())?;
    if !single_photo(&data, &jpeg) {
        return Err(invalid());
    }
    let mut exif_count = 0;
    for segment in jpeg.segments() {
        if segment.marker() == markers::APP2 && segment.contents().starts_with(b"MPF\0") {
            return Err(unsupported());
        }
        if segment.marker() == markers::APP1 && segment.contents().starts_with(b"Exif\0\0") {
            exif_count += 1;
        }
    }
    if exif_count > 1 {
        return Err(invalid());
    }
    let updated = fields::rewrite(jpeg.exif(), edit)?;
    if edit.strip_private {
        jpeg.segments_mut().retain(|part| {
            let bytes = part.contents();
            match part.marker() {
                markers::APP0 => {
                    bytes.len() == 14 && bytes.starts_with(b"JFIF\0") && bytes.ends_with(&[0, 0])
                }
                markers::APP2 => bytes.starts_with(b"ICC_PROFILE\0"),
                markers::APP14 => bytes.len() == 12 && bytes.starts_with(b"Adobe"),
                markers::APP1 | markers::APP3..=markers::APP13 | markers::APP15 | markers::COM => {
                    false
                }
                _ => true,
            }
        });
    }
    jpeg.set_exif(updated.clone());
    if jpeg.exif() != updated {
        return Err(invalid());
    }
    Ok(jpeg.encoder().collect())
}
