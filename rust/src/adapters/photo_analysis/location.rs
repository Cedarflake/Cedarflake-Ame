use crate::adapters::{exif_metadata::complete_primary_fields, media_inspector::read_photo_exif};
use crate::domain::ScanError;
use crate::domain::photo_place::{LocatedPhoto, PhotoCoordinates};
use exif::{Exif, In, Tag, Value};
use std::io::{Read, Seek};

pub(super) fn inspect(reader: impl Read + Seek) -> Result<Option<LocatedPhoto>, ScanError> {
    let Some(raw) = read_photo_exif(reader).map_err(|_| invalid())? else {
        return Ok(None);
    };
    let metadata = complete_primary_fields(raw).ok_or_else(invalid)?;
    let Some(point) = coordinates(&metadata)? else {
        return Ok(None);
    };
    super::places::locate(point).map(Some)
}

fn invalid() -> ScanError {
    ScanError::new(
        "photo_location_invalid",
        "Unable to read the photo location",
    )
}

fn coordinates(metadata: &Exif) -> Result<Option<PhotoCoordinates>, ScanError> {
    let latitude = axis(
        metadata,
        Tag::GPSLatitude,
        Tag::GPSLatitudeRef,
        b'N',
        b'S',
        90,
    )?;
    let longitude = axis(
        metadata,
        Tag::GPSLongitude,
        Tag::GPSLongitudeRef,
        b'E',
        b'W',
        180,
    )?;
    match (latitude, longitude) {
        (None, None) => Ok(None),
        (Some(latitude_e5), Some(longitude_e5)) => Ok(Some(PhotoCoordinates {
            latitude_e5,
            longitude_e5,
        })),
        _ => Err(invalid()),
    }
}

fn axis(
    metadata: &Exif,
    value: Tag,
    reference: Tag,
    positive: u8,
    negative: u8,
    max: u32,
) -> Result<Option<i32>, ScanError> {
    let field = |tag| {
        metadata
            .get_field(tag, In::PRIMARY)
            .map(|entry| &entry.value)
    };
    let (data, sign) = match (field(value), field(reference)) {
        (None, None) => return Ok(None),
        (Some(Value::Rational(parts)), Some(Value::Ascii(values))) => (parts, values),
        _ => return Err(invalid()),
    };
    let [degrees, minutes, seconds] = data.as_slice() else {
        return Err(invalid());
    };
    let [direction] = sign.as_slice() else {
        return Err(invalid());
    };
    let [letter] = direction.as_slice() else {
        return Err(invalid());
    };
    let sign = if *letter == positive {
        1
    } else if *letter == negative {
        -1
    } else {
        return Err(invalid());
    };
    if data.iter().any(|part| part.denom == 0) || minutes.to_f64() >= 60. || seconds.to_f64() >= 60.
    {
        return Err(invalid());
    }
    let decimal = degrees.to_f64() + minutes.to_f64() / 60. + seconds.to_f64() / 3600.;
    if decimal > f64::from(max) {
        return Err(invalid());
    }
    Ok(Some(sign * (decimal * 100_000.).round() as i32))
}

#[cfg(test)]
mod tests;
