use std::cell::Cell;

use image::ImageBuffer;

use super::*;

fn content(width: u32, height: u32) -> RgbImage {
    RgbImage::from_fn(width, height, |x, _| {
        if x < width / 2 {
            Rgb([255, 0, 0])
        } else {
            Rgb([0, 128, 255])
        }
    })
}

fn framed(content: &RgbImage, border: u32, color: u8) -> RgbImage {
    let (width, height) = content.dimensions();
    RgbImage::from_fn(width + border * 2, height + border * 2, |x, y| {
        if (border..width + border).contains(&x) && (border..height + border).contains(&y) {
            *content.get_pixel(x - border, y - border)
        } else {
            Rgb([color; 3])
        }
    })
}

fn reference(image: DynamicImage) -> ReferenceImagePixels {
    let bytes = encoded(image, ImageFormat::Png);
    let cancelled = AtomicBool::new(false);
    let whole = prepare(Cursor::new(&bytes), &cancelled).unwrap();
    let reference = prepare_reference(Cursor::new(&bytes), &cancelled).unwrap();
    assert_eq!(reference.whole, whole);
    reference
}

#[test]
fn reference_recovers_black_and_white_frames_without_changing_the_whole_image() {
    let source = content(32, 20);
    let expected = prepare(
        Cursor::new(encoded(
            DynamicImage::ImageRgb8(source.clone()),
            ImageFormat::Png,
        )),
        &AtomicBool::new(false),
    )
    .unwrap();
    for color in [0, 255] {
        let pixels = reference(DynamicImage::ImageRgb8(framed(&source, 4, color)));
        let cropped = pixels.content.unwrap();
        assert_eq!(cropped, expected);
        assert_eq!(channel(&cropped, 8, 112, 0), 1.0);
        assert_eq!(channel(&cropped, 210, 112, 2), 1.0);
        assert_eq!(
            channel(&pixels.whole, 0, 0, 0),
            if color == 0 { -1.0 } else { 1.0 }
        );
    }
}

#[test]
fn reference_preserves_unframed_night_asymmetric_and_blank_images() {
    let mut night = RgbImage::from_pixel(40, 28, Rgb([0, 0, 0]));
    for y in 0..28 {
        night.put_pixel(0, y, Rgb([0, 0, 2]));
    }
    night.put_pixel(20, 14, Rgb([255, 220, 80]));
    let mut asymmetric = framed(&content(32, 20), 4, 0);
    asymmetric.put_pixel(3, 14, Rgb([10, 20, 30]));
    for image in [
        content(32, 20),
        night,
        asymmetric,
        RgbImage::from_pixel(40, 28, Rgb([0; 3])),
        RgbImage::from_pixel(40, 28, Rgb([255; 3])),
        framed(&content(32, 20), 4, 1),
    ] {
        assert!(reference(DynamicImage::ImageRgb8(image)).content.is_none());
    }
}

#[test]
fn reference_requires_opaque_source_alpha_before_rgb_conversion() {
    let rgb = framed(&content(32, 20), 4, 0);
    let opaque = DynamicImage::ImageRgb8(rgb.clone()).into_rgba8();
    assert!(
        reference(DynamicImage::ImageRgba8(opaque.clone()))
            .content
            .is_some()
    );
    for alpha in [0, 254] {
        let mut image = opaque.clone();
        image.get_pixel_mut(0, 0).0[3] = alpha;
        assert!(reference(DynamicImage::ImageRgba8(image)).content.is_none());
    }
    let mut gray = image::GrayAlphaImage::from_pixel(40, 28, image::LumaA([0, 255]));
    for y in 4..24 {
        for x in 4..36 {
            gray.put_pixel(x, y, image::LumaA([128, 255]));
        }
    }
    assert!(
        reference(DynamicImage::ImageLumaA8(gray.clone()))
            .content
            .is_some()
    );
    gray.get_pixel_mut(39, 27).0[1] = 254;
    assert!(reference(DynamicImage::ImageLumaA8(gray)).content.is_none());
    for alpha in [65534, 65535] {
        let image: ImageBuffer<Rgba<u16>, Vec<u16>> =
            ImageBuffer::from_fn(rgb.width(), rgb.height(), |x, y| {
                let pixel = rgb.get_pixel(x, y).0;
                Rgba([
                    u16::from(pixel[0]) * 257,
                    u16::from(pixel[1]) * 257,
                    u16::from(pixel[2]) * 257,
                    alpha,
                ])
            });
        assert!(
            reference(DynamicImage::ImageRgba16(image))
                .content
                .is_none()
        );
    }
}

#[test]
fn reference_frame_limits_are_inclusive_and_require_enough_content() {
    for (width, height, border, admitted) in [
        (20, 12, 1, false),
        (6, 8, 2, true),
        (8, 16, 3, false),
        (6, 6, 2, false),
    ] {
        let image = framed(&content(width, height), border, 0);
        assert_eq!(
            reference(DynamicImage::ImageRgb8(image)).content.is_some(),
            admitted,
            "content {width}x{height} with frame {border}"
        );
    }
}

struct CountedRead<'a> {
    source: Cursor<Vec<u8>>,
    bytes: &'a Cell<usize>,
}

impl Read for CountedRead<'_> {
    fn read(&mut self, buffer: &mut [u8]) -> io::Result<usize> {
        let read = self.source.read(buffer)?;
        self.bytes.set(self.bytes.get() + read);
        Ok(read)
    }
}

impl Seek for CountedRead<'_> {
    fn seek(&mut self, position: SeekFrom) -> io::Result<u64> {
        self.source.seek(position)
    }
}

#[test]
fn both_reference_views_share_one_bounded_decode() {
    let bytes = encoded(
        DynamicImage::ImageRgb8(framed(&content(32, 20), 4, 0)),
        ImageFormat::Png,
    );
    let cancelled = AtomicBool::new(false);
    let whole_reads = Cell::new(0);
    let expected = prepare(
        CountedRead {
            source: Cursor::new(bytes.clone()),
            bytes: &whole_reads,
        },
        &cancelled,
    )
    .unwrap();
    let reference_reads = Cell::new(0);
    let result = prepare_reference(
        CountedRead {
            source: Cursor::new(bytes),
            bytes: &reference_reads,
        },
        &cancelled,
    )
    .unwrap();
    assert_eq!(result.whole, expected);
    assert!(result.content.is_some());
    assert!(whole_reads.get() > 0);
    assert_eq!(reference_reads.get(), whole_reads.get());
}

struct CancellingView<'a> {
    image: RgbImage,
    cancelled: &'a AtomicBool,
    last_row: Cell<u32>,
}

impl GenericImageView for CancellingView<'_> {
    type Pixel = Rgb<u8>;

    fn dimensions(&self) -> (u32, u32) {
        self.image.dimensions()
    }

    fn get_pixel(&self, x: u32, y: u32) -> Self::Pixel {
        self.last_row.set(y);
        if y == 0 && x == self.image.width() - 1 {
            self.cancelled.store(true, Ordering::Release);
        }
        *self.image.get_pixel(x, y)
    }
}

#[test]
fn frame_scan_stops_at_the_next_row_after_cancellation() {
    let cancelled = AtomicBool::new(false);
    let image = CancellingView {
        image: framed(&content(32, 20), 4, 0),
        cancelled: &cancelled,
        last_row: Cell::new(0),
    };
    assert_eq!(
        frame::content_region(&image, &cancelled).unwrap_err().code,
        "classification_cancelled"
    );
    assert_eq!(image.last_row.get(), 0);
}

#[test]
fn reference_keeps_decode_limits_and_never_returns_partial_results_on_cancellation() {
    let cancelled = AtomicBool::new(true);
    assert_eq!(
        prepare_reference(Cursor::new([]), &cancelled)
            .unwrap_err()
            .code,
        "classification_cancelled"
    );
    let bytes = encoded(
        DynamicImage::ImageRgb8(framed(&content(32, 20), 4, 0)),
        ImageFormat::Png,
    );
    let cancelled = AtomicBool::new(false);
    let reader = CancelsDuringRead {
        source: Cursor::new(bytes),
        cancelled: &cancelled,
    };
    assert!(prepare_reference(reader, &cancelled).is_err());
    assert_eq!(
        prepare_reference(UnavailableSource, &AtomicBool::new(false))
            .unwrap_err()
            .code,
        "classification_source_read_failed"
    );
    assert_eq!(
        prepare_reference(Cursor::new(b"not an image"), &AtomicBool::new(false))
            .unwrap_err()
            .code,
        "classification_image_decode_failed"
    );
    let oversized = DynamicImage::ImageRgb8(RgbImage::new(MAX_DIMENSION + 1, 1));
    assert!(
        prepare_reference(
            Cursor::new(encoded(oversized, ImageFormat::Png)),
            &AtomicBool::new(false)
        )
        .is_err()
    );
}
