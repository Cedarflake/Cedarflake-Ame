use std::collections::BTreeMap;
use std::io::Cursor;

use exif::{Exif, Field, In, Reader, Tag, Value, experimental::Writer};
use img_parts::Bytes;
use time::{Date, Duration, Month, PrimitiveDateTime, Time};

use crate::adapters::exif_metadata::{complete_primary_fields, first_capture_time};
use crate::domain::file_operations::FileOperationIssueKind as Kind;
use crate::domain::media_metadata::PhotoMetadataEdit;

use super::{EditResult, invalid, issue};

const MAX_EXIF: usize = 65527;
type Fields = BTreeMap<Tag, Field>;

pub(super) fn rewrite(raw: Option<Bytes>, edit: &PhotoMetadataEdit) -> EditResult<Option<Bytes>> {
    if raw.as_ref().is_some_and(|buf| buf.len() > MAX_EXIF) {
        return Err(invalid());
    }
    let exif = raw
        .as_ref()
        .map(|buf| complete_primary_fields(buf.to_vec()).ok_or_else(invalid))
        .transpose()?;
    let mut fields = retained(exif.as_ref(), edit.strip_private)?;
    if let Some(local) = &edit.capture_time {
        set_original(
            &mut fields,
            &local.replace('-', ":").replace('T', " "),
            "",
            "",
        );
    } else if let Some(minutes) = edit.shift_minutes {
        let capture = exif
            .as_ref()
            .and_then(|exif| first_capture_time(exif, |_| {}))
            .ok_or_else(|| {
                issue(
                    Kind::CaptureTimeMissing,
                    "This photo has no valid EXIF capture time to shift",
                )
            })?;
        let mut evidence = capture.raw_value.split('|');
        let stamp = evidence.next().ok_or_else(invalid)?;
        let subseconds = evidence.next().ok_or_else(invalid)?;
        let offset = evidence.next().ok_or_else(invalid)?;
        set_original(&mut fields, &shift(stamp, minutes)?, subseconds, offset);
    }
    for (tag, value) in [
        (Tag::Make, &edit.camera_make),
        (Tag::Model, &edit.camera_model),
        (Tag::Artist, &edit.artist),
    ] {
        if let Some(value) = value {
            put(&mut fields, tag, value);
        }
    }
    if fields.is_empty() {
        return Ok(None);
    }
    let mut writer = Writer::new();
    for field in fields.values() {
        writer.push_field(field);
    }
    let mut output = Cursor::new(Vec::new());
    writer
        .write(&mut output, exif.as_ref().is_none_or(Exif::little_endian))
        .map_err(|_| invalid())?;
    let output = output.into_inner();
    if output.len() > MAX_EXIF {
        return Err(invalid());
    }
    let check = Reader::new()
        .read_raw(output.clone())
        .map_err(|_| invalid())?;
    for tag in [
        Tag::Orientation,
        Tag::Make,
        Tag::Model,
        Tag::Artist,
        Tag::DateTimeOriginal,
        Tag::SubSecTimeOriginal,
        Tag::OffsetTimeOriginal,
    ] {
        if !same(fields.get(&tag), check.get_field(tag, In::PRIMARY)) {
            return Err(invalid());
        }
    }
    Ok(Some(output.into()))
}

fn same(left: Option<&Field>, right: Option<&Field>) -> bool {
    match (left.map(|f| &f.value), right.map(|f| &f.value)) {
        (None, None) => true,
        (Some(Value::Ascii(a)), Some(Value::Ascii(b))) => a == b,
        (Some(Value::Short(a)), Some(Value::Short(b))) => a == b,
        _ => false,
    }
}

fn retained(exif: Option<&Exif>, strip: bool) -> EditResult<Fields> {
    let mut out = Fields::new();
    let Some(exif) = exif else { return Ok(out) };
    if exif.fields().len() > 512 {
        return Err(invalid());
    }
    for field in exif.fields() {
        // Materializing aliases to a large, NUL-filled field must stop before expanding a second one.
        if let Value::Ascii(values) = &field.value
            && values.len() > 64
        {
            return Err(invalid());
        }
        if field.ifd_num != In::PRIMARY
            || field.tag == Tag::MakerNote
            || (strip && field.tag != Tag::Orientation)
        {
            continue;
        }
        if field.tag == Tag::Orientation
            && !matches!(&field.value, Value::Short(value) if matches!(value.as_slice(),[1..=8]))
        {
            return Err(invalid());
        }
        if matches!(field.value, Value::Unknown(..))
            || out.insert(field.tag, field.clone()).is_some()
        {
            return Err(invalid());
        }
    }
    Ok(out)
}

fn put(fields: &mut Fields, tag: Tag, text: &str) {
    fields.insert(
        tag,
        Field {
            tag,
            ifd_num: In::PRIMARY,
            value: Value::Ascii(vec![text.as_bytes().to_vec()]),
        },
    );
}

fn set_original(fields: &mut Fields, stamp: &str, sub: &str, offset: &str) {
    for (tag, value) in [
        (Tag::DateTimeOriginal, stamp),
        (Tag::SubSecTimeOriginal, sub),
        (Tag::OffsetTimeOriginal, offset),
    ] {
        if value.is_empty() {
            fields.remove(&tag);
        } else {
            put(fields, tag, value);
        }
    }
}

fn shift(stamp: &str, minutes: i32) -> EditResult<String> {
    let date = exif::DateTime::from_ascii(stamp.as_bytes()).map_err(|_| invalid())?;
    let month = Month::try_from(date.month).map_err(|_| invalid())?;
    let local = PrimitiveDateTime::new(
        Date::from_calendar_date(i32::from(date.year), month, date.day).map_err(|_| invalid())?,
        Time::from_hms(date.hour, date.minute, date.second).map_err(|_| invalid())?,
    );
    let value = local
        .checked_add(Duration::minutes(i64::from(minutes)))
        .filter(|value| (1..=9999).contains(&value.year()))
        .ok_or_else(invalid)?;
    Ok(format!(
        "{:04}:{:02}:{:02} {:02}:{:02}:{:02}",
        value.year(),
        u8::from(value.month()),
        value.day(),
        value.hour(),
        value.minute(),
        value.second()
    ))
}
