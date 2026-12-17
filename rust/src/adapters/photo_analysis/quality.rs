use super::unavailable;
use crate::domain::{ScanError, photo_quality::PhotoQuality};
use image::{DynamicImage, GrayImage};
use std::sync::atomic::{AtomicBool, Ordering};

pub(super) const EDGE: u32 = 768;
const RADIUS: u32 = 4;
const WINDOW: u32 = 2 * RADIUS + 1;

pub(super) fn measure(
    image: DynamicImage,
    (width, height): (u32, u32),
    cancel: &AtomicBool,
) -> Result<PhotoQuality, ScanError> {
    if width == 0 || height == 0 || cancel.load(Ordering::Acquire) {
        return Err(unavailable());
    }
    let scaled = if image.width().max(image.height()) > EDGE {
        image.thumbnail(EDGE, EDGE)
    } else {
        image
    };
    let mut samples = scaled.to_luma_alpha8();
    let mut count = 0u64;
    let mut total = 0u64;
    let mut dark = 0u64;
    let mut bright = 0u64;
    for sample in samples.pixels_mut() {
        let [luma, alpha] = sample.0;
        if alpha < 128 {
            sample[0] = 128;
            continue;
        }
        count += 1;
        total += u64::from(luma);
        dark += u64::from(luma <= 20);
        bright += u64::from(luma >= 235);
    }
    if count == 0 || cancel.load(Ordering::Acquire) {
        return Err(unavailable());
    }
    let gray = DynamicImage::ImageLumaA8(samples).into_luma8();
    Ok(PhotoQuality {
        width,
        height,
        detail: edge_loss(&gray),
        mean: (total / count) as u8,
        dark: (dark * 1000 / count) as u16,
        bright: (bright * 1000 / count) as u16,
    })
}

// A sharp edge loses much of its contrast after a second blur. Adjacent
// box averages differ only by their entering and leaving samples.
fn edge_loss(gray: &GrayImage) -> Option<u16> {
    let (width, height) = gray.dimensions();
    if width.min(height) < 64 {
        return None;
    }
    let bytes = gray.as_raw();
    let stride = width as usize;
    let mut energy = 0u64;
    let mut loss = 0u64;
    for y in RADIUS + 1..height - RADIUS {
        for x in RADIUS + 1..width - RADIUS {
            let i = y as usize * stride + x as usize;
            for step in [1, stride] {
                let contrast = bytes[i].abs_diff(bytes[i - step]);
                if contrast < 2 {
                    continue;
                }
                let original = u32::from(contrast) * WINDOW;
                let spread = bytes[i + RADIUS as usize * step]
                    .abs_diff(bytes[i - (RADIUS + 1) as usize * step]);
                energy += u64::from(original);
                loss += u64::from(original.saturating_sub(u32::from(spread)));
            }
        }
    }
    // Flat backgrounds provide no evidence of blur.
    (energy > u64::from(width) * u64::from(height)).then(|| (1000 * loss / energy) as u16)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::photo_quality::QualityIssue;
    use image::{Luma, Rgba, RgbaImage};
    fn quality(image: GrayImage) -> PhotoQuality {
        let dimensions = image.dimensions();
        measure(
            DynamicImage::ImageLuma8(image),
            dimensions,
            &AtomicBool::new(false),
        )
        .unwrap()
    }
    #[test]
    fn quality_uses_the_original_dimensions_of_a_reduced_camera_jpeg() {
        let original = (5040, 3456);
        let mut encoded = Vec::new();
        image::codecs::jpeg::JpegEncoder::new(&mut encoded)
            .encode(
                &vec![122; original.0 as usize * original.1 as usize],
                original.0,
                original.1,
                image::ExtendedColorType::L8,
            )
            .unwrap();
        let cancel = AtomicBool::new(false);
        let sampled = crate::adapters::classification_image_input::pixels::sample(
            std::io::Cursor::new(&encoded),
            original,
            EDGE,
            &cancel,
        )
        .unwrap();
        assert!(sampled.width() < original.0);
        let result = measure(sampled, original, &cancel).unwrap();
        assert_eq!((result.width, result.height), original);
        assert!(!result.has(QualityIssue::Small));
    }

    #[test]
    fn image_quality_separates_focus_exposure_and_original_size() {
        let sample = GrayImage::from_fn(720, 720, |x, y| {
            Luma([if (x / 30 + y / 30) % 2 == 0 { 44 } else { 210 }])
        });
        let sharp = quality(sample.clone());
        let blurred = quality(image::imageops::blur(&sample, 5.0));
        assert!(!sharp.has(QualityIssue::SoftFocus));
        assert!(blurred.has(QualityIssue::SoftFocus), "{blurred:?}");
        assert!(!sharp.has(QualityIssue::Small));
        let dim = quality(GrayImage::from_pixel(256, 256, Luma([8])));
        assert!(dim.has(QualityIssue::Underexposed) && dim.has(QualityIssue::Small));
        assert!(!dim.has(QualityIssue::SoftFocus));
        let light = quality(GrayImage::from_pixel(2400, 1600, Luma([248])));
        assert!(light.has(QualityIssue::Overexposed) && !light.has(QualityIssue::Small));
        let clear = DynamicImage::ImageRgba8(RgbaImage::from_pixel(70, 70, Rgba([0, 0, 0, 0])));
        assert!(measure(clear, (70, 70), &AtomicBool::new(false)).is_err());
    }
}
