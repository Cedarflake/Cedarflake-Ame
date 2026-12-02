use std::sync::atomic::AtomicBool;

use image::{DynamicImage, GenericImageView, Rgb};

use crate::domain::ScanError;

use super::check_cancelled;

#[derive(Debug)]
pub(super) struct ContentRegion {
    pub x: u32,
    pub y: u32,
    pub width: u32,
    pub height: u32,
}

pub(super) fn supports_content_view(
    image: &DynamicImage,
    cancelled: &AtomicBool,
) -> Result<bool, ScanError> {
    check_cancelled(cancelled)?;
    let (samples, channels) = match image {
        DynamicImage::ImageLuma8(_) | DynamicImage::ImageRgb8(_) => return Ok(true),
        DynamicImage::ImageLumaA8(pixels) => (pixels.as_raw(), 2),
        DynamicImage::ImageRgba8(pixels) => (pixels.as_raw(), 4),
        // Conversion can hide fractional alpha or near-black colors in higher-depth inputs.
        _ => return Ok(false),
    };
    if image.width() == 0 {
        return Ok(false);
    }
    for row in samples.chunks_exact(image.width() as usize * channels) {
        check_cancelled(cancelled)?;
        if row
            .chunks_exact(channels)
            .any(|pixel| pixel[channels - 1] != 255)
        {
            return Ok(false);
        }
    }
    Ok(true)
}

pub(super) fn content_region(
    image: &impl GenericImageView<Pixel = Rgb<u8>>,
    cancelled: &AtomicBool,
) -> Result<Option<ContentRegion>, ScanError> {
    check_cancelled(cancelled)?;
    let (width, height) = image.dimensions();
    if width == 0 || height == 0 {
        return Ok(None);
    }
    let color = image.get_pixel(0, 0);
    if color != Rgb([0; 3]) && color != Rgb([255; 3]) {
        return Ok(None);
    }
    let (mut left, mut top, mut right, mut bottom) = (width, height, 0, 0);
    for y in 0..height {
        check_cancelled(cancelled)?;
        for x in 0..width {
            if image.get_pixel(x, y) != color {
                left = left.min(x);
                top = top.min(y);
                right = right.max(x + 1);
                bottom = bottom.max(y + 1);
            }
        }
    }
    check_cancelled(cancelled)?;
    if right == 0
        || left < 2
        || left != top
        || left != width - right
        || left != height - bottom
        || u64::from(left) * 5 > u64::from(width.min(height))
    {
        return Ok(None);
    }
    let area = u64::from(right - left) * u64::from(bottom - top);
    if area * 5 < u64::from(width) * u64::from(height) * 2 {
        return Ok(None);
    }
    Ok(Some(ContentRegion {
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
    }))
}
