use super::inspect;
use crate::adapters::photo_analysis::places;
use crate::domain::photo_place::PhotoCoordinates;
use exif::{Field, In, Rational, Tag, Value, experimental::Writer};
use image::{ExtendedColorType, ImageEncoder, codecs::jpeg::JpegEncoder};
use std::io::Cursor;

fn photo(directions: [u8; 2], lat: [(u32, u32); 3], longitude: bool) -> Cursor<Vec<u8>> {
    let field = |tag, value| Field {
        tag,
        ifd_num: In::PRIMARY,
        value,
    };
    let dms = |parts: [(u32, u32); 3]| {
        Value::Rational(parts.map(|(num, denom)| Rational { num, denom }).to_vec())
    };
    let fields = [
        field(Tag::GPSLatitudeRef, Value::Ascii(vec![vec![directions[0]]])),
        field(Tag::GPSLatitude, dms(lat)),
        field(
            Tag::GPSLongitudeRef,
            Value::Ascii(vec![vec![directions[1]]]),
        ),
        field(Tag::GPSLongitude, dms([(139, 1), (45, 1), (0, 1)])),
    ];
    let mut exif = Cursor::new(Vec::new());
    let mut writer = Writer::new();
    for field in &fields[..if longitude { 4 } else { 2 }] {
        writer.push_field(field);
    }
    writer.write(&mut exif, false).unwrap();
    let mut bytes = Vec::new();
    let mut encoder = JpegEncoder::new(&mut bytes);
    encoder.set_exif_metadata(exif.into_inner()).unwrap();
    encoder
        .write_image(&[0; 12], 2, 2, ExtendedColorType::Rgb8)
        .unwrap();
    Cursor::new(bytes)
}

#[test]
fn photo_location_reads_both_hemispheres_and_uses_offline_names_or_cells() {
    let latitude = [(35, 1), (41, 1), (15, 2)];
    let tokyo = inspect(photo(*b"NE", latitude, true)).unwrap().unwrap();
    assert_eq!(
        tokyo.coordinates,
        PhotoCoordinates {
            latitude_e5: 3_568_542,
            longitude_e5: 13_975_000
        }
    );
    assert_eq!(places::area(tokyo.area_id).unwrap().english, "Tokyo");
    let pacific = inspect(photo(*b"SW", latitude, true)).unwrap().unwrap();
    assert_eq!(
        pacific.coordinates,
        PhotoCoordinates {
            latitude_e5: -3_568_542,
            longitude_e5: -13_975_000
        }
    );
    let grid = places::area(pacific.area_id).unwrap();
    assert!(grid.english.is_empty());
    assert_eq!(
        places::locate(grid.center).unwrap().area_id,
        pacific.area_id
    );
}

#[test]
fn photo_location_distinguishes_absent_coordinates_from_invalid_fixes() {
    let mut bytes = Vec::new();
    JpegEncoder::new(&mut bytes)
        .write_image(&[0; 12], 2, 2, ExtendedColorType::Rgb8)
        .unwrap();
    assert_eq!(inspect(Cursor::new(bytes)).unwrap(), None);
    let zero = [(0, 1); 3];
    assert!(inspect(photo(*b"NE", zero, false)).is_err());
    assert!(inspect(photo(*b"NU", zero, true)).is_err());
    for latitude in [
        [(90, 1), (0, 1), (1, 1)],
        [(1, 1), (60, 1), (0, 1)],
        [(1, 1), (0, 1), (0, 0)],
    ] {
        assert!(inspect(photo(*b"NE", latitude, true)).is_err());
    }
}
