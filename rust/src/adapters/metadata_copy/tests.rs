use std::io::Cursor;

use exif::{Field, In, Reader, Tag, Value, experimental::Writer};
use image::{ImageFormat, Rgb, RgbImage};
use img_parts::{
    ImageEXIF,
    jpeg::{Jpeg, JpegSegment, markers},
    png::{Png, PngChunk},
};

use crate::domain::file_operations::FileAction;

use super::*;

fn original() -> Bytes {
    let mut cursor = Cursor::new(Vec::new());
    let fields = [
        (Tag::Make, Value::Ascii(vec![b"Original".to_vec()])),
        (Tag::Orientation, Value::Short(vec![6])),
        (Tag::Artist, Value::Ascii(vec![b"Owner".to_vec()])),
        (
            Tag::DateTimeDigitized,
            Value::Ascii(vec![b"2024:02:29 23:58:30".to_vec()]),
        ),
        (
            Tag::SubSecTimeDigitized,
            Value::Ascii(vec![b"123".to_vec()]),
        ),
        (
            Tag::OffsetTimeDigitized,
            Value::Ascii(vec![b"+08:00".to_vec()]),
        ),
        (Tag::GPSLatitudeRef, Value::Ascii(vec![b"N".to_vec()])),
        (
            Tag::GPSLatitude,
            Value::Rational(vec![(35, 1).into(), (30, 1).into(), (0, 1).into()]),
        ),
        (Tag::MakerNote, Value::Undefined(b"maker-data".to_vec(), 0)),
    ]
    .map(|(tag, value)| Field {
        tag,
        value,
        ifd_num: In::PRIMARY,
    });
    let mut writer = Writer::new();
    for field in &fields {
        writer.push_field(field);
    }
    writer.set_jpeg(b"hidden-thumbnail", In::THUMBNAIL);
    writer.write(&mut cursor, false).unwrap();
    cursor.into_inner().into()
}

fn photo(format: ImageFormat) -> Vec<u8> {
    let mut cursor = Cursor::new(Vec::new());
    RgbImage::from_fn(30, 12, |x, y| Rgb([x as u8, y as u8, 88]))
        .write_to(&mut cursor, format)
        .unwrap();
    cursor.into_inner()
}

fn fixture(format: ImageFormat) -> Vec<u8> {
    let data = photo(format);
    if format == ImageFormat::Jpeg {
        let mut image = Jpeg::from_bytes(data.into()).unwrap();
        image.segments_mut().insert(
            0,
            JpegSegment::new_with_contents(
                markers::APP1,
                Bytes::from_static(b"http://ns.adobe.com/xap/1.0/\0private-location"),
            ),
        );
        image.segments_mut().insert(
            0,
            JpegSegment::new_with_contents(markers::COM, Bytes::from_static(b"private-location")),
        );
        image.set_exif(Some(original()));
        image.encoder().bytes().to_vec()
    } else {
        let mut image = Png::from_bytes(data.into()).unwrap();
        image.chunks_mut().insert(
            1,
            PngChunk::new(*b"tEXt", Bytes::from_static(b"Comment\0private-location")),
        );
        image.set_exif(Some(original()));
        image.encoder().bytes().to_vec()
    }
}

fn scrub() -> PhotoMetadataEdit {
    PhotoMetadataEdit {
        strip_private: true,
        capture_time: None,
        shift_minutes: None,
        camera_make: None,
        camera_model: None,
        artist: None,
    }
}

fn read(data: &[u8]) -> exif::Exif {
    Reader::new()
        .read_from_container(&mut Cursor::new(data))
        .unwrap()
}

fn output(data: &[u8], change: &PhotoMetadataEdit) -> Vec<u8> {
    let result = prepare(data.to_vec(), change).unwrap();
    let bytes = result.chunks().flatten().copied().collect::<Vec<_>>();
    assert_eq!(bytes.len() as u64, result.length);
    assert_eq!(result.unchanged, bytes == data);
    assert_eq!(
        image::load_from_memory(data).unwrap(),
        image::load_from_memory(&bytes).unwrap()
    );
    bytes
}

#[test]
fn strip_discards_all_descriptions_gps_and_previews_with_orientation_and_pixels_unchanged() {
    for format in [ImageFormat::Jpeg, ImageFormat::Png] {
        let data = fixture(format);
        let clean = output(&data, &scrub());
        let exif = read(&clean);
        let tags = exif.fields().map(|f| f.tag).collect::<Vec<_>>();
        assert_eq!(tags, [Tag::Orientation]);
        assert_eq!(
            exif.get_field(Tag::Orientation, In::PRIMARY)
                .unwrap()
                .value
                .get_uint(0),
            Some(6)
        );
        for marker in [
            "private-location",
            "hidden-thumbnail",
            "maker-data",
            "Original",
            "Owner",
        ] {
            assert!(data.windows(marker.len()).any(|v| v == marker.as_bytes()));
            assert!(!clean.windows(marker.len()).any(|v| v == marker.as_bytes()));
        }
        assert_eq!(output(&clean, &scrub()), clean);
    }
}

#[test]
fn shift_and_set_time_have_separate_evidence_and_do_not_infer_a_zone() {
    let edit = PhotoMetadataEdit {
        shift_minutes: Some(5),
        strip_private: false,
        camera_model: Some("Model 5".into()),
        artist: Some("星野".into()),
        ..scrub()
    };
    for format in [ImageFormat::Png, ImageFormat::Jpeg] {
        let shifted = output(&fixture(format), &edit);
        let exif = read(&shifted);
        for (tag, expected) in [
            (Tag::DateTimeOriginal, "2024:03:01 00:03:30"),
            (Tag::Make, "Original"),
            (Tag::Model, "Model 5"),
            (Tag::Artist, "星野"),
            (Tag::SubSecTimeOriginal, "123"),
            (Tag::OffsetTimeOriginal, "+08:00"),
        ] {
            let field = exif.get_field(tag, In::PRIMARY).unwrap();
            assert!(matches!(&field.value,Value::Ascii(v) if v[0]==expected.as_bytes()));
        }
        assert!(exif.get_field(Tag::GPSLatitude, In::PRIMARY).is_some());
        assert!(exif.get_field(Tag::MakerNote, In::PRIMARY).is_none());
        let correction = PhotoMetadataEdit {
            strip_private: false,
            capture_time: Some("2016-02-29T21:33:58".into()),
            ..scrub()
        };
        for data in [shifted, photo(format)] {
            let set = output(&data, &correction);
            let exif = read(&set);
            assert!(
                exif.get_field(Tag::SubSecTimeOriginal, In::PRIMARY)
                    .is_none()
            );
            assert!(
                exif.get_field(Tag::OffsetTimeOriginal, In::PRIMARY)
                    .is_none()
            );
            assert!(
                matches!(&exif.get_field(Tag::DateTimeOriginal,In::PRIMARY).unwrap().value,Value::Ascii(v) if v[0]==b"2016:02:29 21:33:58")
            );
        }
    }
}

#[test]
fn protects_file_action_boundary_and_rejects_ambiguous_or_unreadable_input() {
    let copy = FileAction::Copy;
    assert!(scrub().validate_for(copy).is_ok());
    assert!(scrub().validate_for(FileAction::UpdateMetadata).is_ok());
    assert!(FileAction::UpdateMetadata.validate_metadata(None).is_err());
    for action in [
        FileAction::Move,
        FileAction::Rename,
        FileAction::Recycle,
        FileAction::DeletePermanently,
    ] {
        assert!(scrub().validate_for(action).is_err());
    }
    let mut edit = PhotoMetadataEdit {
        shift_minutes: Some(1),
        ..scrub()
    };
    assert!(edit.validate_for(copy).is_err());
    edit.strip_private = false;
    edit.capture_time = Some("2023-01-01T12:00:00".into());
    assert!(edit.validate_for(copy).is_err());
    edit.shift_minutes = None;
    assert!(edit.validate_for(copy).is_ok());
    for stamp in [
        "",
        "2023-02-29T12:00:00",
        "0000-01-01T12:00:00",
        "2016-06-10T24:00:00",
        "2016-06-10T01:00:9x",
    ] {
        edit.capture_time = Some(stamp.to_owned());
        assert!(edit.validate_for(copy).is_err());
    }
    let jpeg = photo(ImageFormat::Jpeg);
    let png = photo(ImageFormat::Png);
    let mut late = jpeg.clone();
    let last = late.len() - 2;
    late.splice(last..last, [0xff, markers::COM, 0, 3, b'X']);
    for data in [
        vec![],
        b"GIF89a".to_vec(),
        jpeg[..last].to_vec(),
        late,
        [jpeg.as_slice(), &jpeg].concat(),
        png[..png.len() - 2].to_vec(),
    ] {
        assert!(prepare(data, &scrub()).is_err());
    }
    assert_eq!(
        prepare(
            png,
            &PhotoMetadataEdit {
                strip_private: false,
                shift_minutes: Some(3),
                ..scrub()
            }
        )
        .err()
        .unwrap()
        .kind,
        Kind::CaptureTimeMissing
    );
}

#[test]
fn corrects_an_omitted_child_terminator_but_rejects_incomplete_fields() {
    // Big-endian primary IFD → EXIF directory, immediately followed by
    // the capture date at offset 40, without four bytes of padding.
    let compact = b"MM\0*\0\0\0\x08\0\x01\x87\x69\0\x04\0\0\0\x01\0\0\0\x1a\0\0\0\0\
                    \0\x01\x90\x03\0\x02\0\0\0\x14\0\0\0\x282024:02:29 21:00:00\0";
    let edit = PhotoMetadataEdit {
        strip_private: false,
        shift_minutes: Some(180),
        ..scrub()
    };
    let rewrite = |data: &[u8], change: &PhotoMetadataEdit| {
        fields::rewrite(Some(Bytes::copy_from_slice(data)), change)
    };
    let output = rewrite(compact, &edit).unwrap().unwrap();
    let parsed = Reader::new().read_raw(output.to_vec()).unwrap();
    assert!(
        matches!(&parsed.get_field(Tag::DateTimeOriginal, In::PRIMARY).unwrap().value,
      Value::Ascii(values) if values[0] == b"2024:03:01 00:00:00")
    );
    assert!(rewrite(compact, &scrub()).unwrap().is_none());
    let missing = &compact[..compact.len() - 1];
    for change in [&edit, &scrub()] {
        assert!(rewrite(missing, change).is_err());
        let mut invalid = compact.to_vec();
        invalid[21] = 0xff;
        assert!(rewrite(&invalid, change).is_err());
    }
}
