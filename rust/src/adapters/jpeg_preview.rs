use std::io::{BufReader, Read};

use exif::{In, Reader, Tag};
use image::metadata::Orientation;
use image::{DynamicImage, GrayImage, RgbImage};
use jpeg_decoder::{Decoder, Error, ImageInfo, PixelFormat};

use crate::domain::ImageOrientation;

use super::image_orientation::{apply_image_orientation, from_image_orientation};

#[cfg(test)]
mod decode_tests;

#[derive(Debug)]
pub(crate) struct DecodedJpegPreview {
    pub(crate) image: DynamicImage,
    pub(crate) source_width: u32,
    pub(crate) source_height: u32,
}

#[derive(Debug)]
pub(crate) enum JpegPreviewDecode {
    Decoded(DecodedJpegPreview),
    UnsupportedPixelFormat,
}

#[derive(Debug)]
pub(crate) enum JpegPreviewError {
    Decoder(Error),
    ResourceLimit,
    InvalidOutput,
}

impl From<Error> for JpegPreviewError {
    fn from(error: Error) -> Self {
        Self::Decoder(error)
    }
}

impl std::fmt::Display for JpegPreviewError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Decoder(error) => std::fmt::Display::fmt(error, formatter),
            Self::ResourceLimit => {
                formatter.write_str("The JPEG decode exceeds its resource limit")
            }
            Self::InvalidOutput => {
                formatter.write_str("The JPEG decoder returned inconsistent output")
            }
        }
    }
}

pub(crate) fn decode_scaled_jpeg(
    source: impl Read,
    requested_edge: u32,
    max_decoding_buffer_size: u64,
) -> Result<JpegPreviewDecode, JpegPreviewError> {
    let decoder = open_decoder(source, max_decoding_buffer_size)?;
    scaled(decoder, requested_edge, max_decoding_buffer_size)
}

pub(crate) fn decode_large_photo_sample(
    source: impl Read,
    requested_edge: u32,
) -> Result<DecodedJpegPreview, JpegPreviewError> {
    const BUDGET: u64 = 64 * 1024 * 1024;
    let decoder = open_decoder(source, BUDGET)?;
    let info = decoder.info().ok_or(JpegPreviewError::InvalidOutput)?;
    // Progressive coefficients can occupy the entire source raster even at reduced output.
    if info.coding_process != jpeg_decoder::CodingProcess::DctSequential
        || !matches!(info.pixel_format, PixelFormat::L8 | PixelFormat::RGB24)
        || info.width.max(info.height) > 16_384
        || u64::from(info.width) * u64::from(info.height) > 64_000_000
    {
        return Err(JpegPreviewError::ResourceLimit);
    }
    match scaled(decoder, requested_edge, BUDGET)? {
        JpegPreviewDecode::Decoded(value) => Ok(value),
        JpegPreviewDecode::UnsupportedPixelFormat => Err(JpegPreviewError::InvalidOutput),
    }
}

fn open_decoder<R: Read>(
    source: R,
    max_decoding_buffer_size: u64,
) -> Result<Decoder<BufReader<R>>, JpegPreviewError> {
    let mut decoder = Decoder::new(BufReader::new(source));
    decoder.set_max_decoding_buffer_size(
        max_decoding_buffer_size
            .try_into()
            .map_err(|_| JpegPreviewError::ResourceLimit)?,
    );
    decoder.read_info()?;
    Ok(decoder)
}

fn scaled(
    mut decoder: Decoder<impl Read>,
    requested_edge: u32,
    max_decoding_buffer_size: u64,
) -> Result<JpegPreviewDecode, JpegPreviewError> {
    let original = decoder.info().ok_or(JpegPreviewError::InvalidOutput)?;
    if !matches!(original.pixel_format, PixelFormat::L8 | PixelFormat::RGB24) {
        // Validate the source before asking the general decoder for a different pixel format.
        // Its permissive EOF recovery must not turn corrupt CMYK data into a ready preview.
        validate_output_budget(original, max_decoding_buffer_size)?;
        drop(decoder.decode()?);
        return Ok(JpegPreviewDecode::UnsupportedPixelFormat);
    }
    let requested_edge =
        u16::try_from(requested_edge).map_err(|_| JpegPreviewError::ResourceLimit)?;
    decoder.scale(requested_edge, requested_edge)?;
    validate_output_budget(
        decoder.info().ok_or(JpegPreviewError::InvalidOutput)?,
        max_decoding_buffer_size,
    )?;
    let pixels = decoder.decode()?;
    let decoded = decoder.info().ok_or(JpegPreviewError::InvalidOutput)?;
    let mut image = match decoded.pixel_format {
        PixelFormat::L8 => DynamicImage::ImageLuma8(
            GrayImage::from_raw(u32::from(decoded.width), u32::from(decoded.height), pixels)
                .ok_or(JpegPreviewError::InvalidOutput)?,
        ),
        PixelFormat::RGB24 => DynamicImage::ImageRgb8(
            RgbImage::from_raw(u32::from(decoded.width), u32::from(decoded.height), pixels)
                .ok_or(JpegPreviewError::InvalidOutput)?,
        ),
        PixelFormat::L16 | PixelFormat::CMYK32 => {
            return Ok(JpegPreviewDecode::UnsupportedPixelFormat);
        }
    };
    let orientation = exif_orientation(decoder.exif_data());
    apply_image_orientation(&mut image, orientation);
    let (source_width, source_height) =
        orientation.display_dimensions(u32::from(original.width), u32::from(original.height));
    Ok(JpegPreviewDecode::Decoded(DecodedJpegPreview {
        image,
        source_width,
        source_height,
    }))
}

fn validate_output_budget(info: ImageInfo, budget: u64) -> Result<(), JpegPreviewError> {
    let bytes_per_pixel = match info.pixel_format {
        PixelFormat::L8 => 1,
        PixelFormat::L16 => 2,
        PixelFormat::RGB24 => 3,
        PixelFormat::CMYK32 => 4,
    };
    // jpeg-decoder reports its allocation limit as Format. Establish the bounded raster
    // first, so that a resource refusal cannot be mistaken for corrupt source content.
    let bytes = u64::from(info.width) * u64::from(info.height) * bytes_per_pixel;
    if bytes > budget {
        return Err(JpegPreviewError::ResourceLimit);
    }
    Ok(())
}

fn exif_orientation(raw_exif: Option<&[u8]>) -> ImageOrientation {
    let Some(raw_exif) = raw_exif else {
        return ImageOrientation::default();
    };
    let Ok(exif) = Reader::new().read_raw(raw_exif.to_vec()) else {
        return ImageOrientation::default();
    };
    let Some(value) = exif
        .get_field(Tag::Orientation, In::PRIMARY)
        .and_then(|field| field.value.get_uint(0))
        .and_then(|value| u8::try_from(value).ok())
        .and_then(Orientation::from_exif)
    else {
        return ImageOrientation::default();
    };
    from_image_orientation(value)
}

#[cfg(test)]
mod tests {
    use std::fs::File;

    use image::codecs::jpeg::JpegEncoder;
    use image::{ExtendedColorType, ImageEncoder, Rgb, RgbImage};
    use tempfile::tempdir;

    use super::super::local_files::canonical_source_root_path;
    use super::*;

    #[test]
    fn high_resolution_jpeg_is_reduced_during_decode() {
        let directory = tempdir().expect("temporary directory");
        let source_path = directory.path().join("large.jpg");
        let source = RgbImage::from_fn(4096, 3072, |x, y| {
            Rgb([
                u8::try_from((x / 32) % 256).expect("red channel"),
                u8::try_from((y / 24) % 256).expect("green channel"),
                u8::try_from(((x + y) / 48) % 256).expect("blue channel"),
            ])
        });
        source.save(&source_path).expect("large jpeg fixture");
        drop(source);
        let source_root = canonical_source_root_path(directory.path()).expect("canonical root");

        let JpegPreviewDecode::Decoded(decoded) = decode_scaled_jpeg(
            super::super::local_files::open_source_file(&source_path, &source_root)
                .expect("open source"),
            256,
            256 * 1024 * 1024,
        )
        .expect("scaled jpeg decode") else {
            panic!("RGB fixture must use scaled decoding")
        };
        let scaled_thumbnail = decoded.image.thumbnail(256, 256).to_rgb8();
        let full_thumbnail = image::open(&source_path)
            .expect("full jpeg decode")
            .thumbnail(256, 256)
            .to_rgb8();
        let absolute_error = scaled_thumbnail
            .as_raw()
            .iter()
            .zip(full_thumbnail.as_raw())
            .map(|(scaled, full)| u64::from(scaled.abs_diff(*full)))
            .sum::<u64>();
        let mean_absolute_error = absolute_error as f64 / scaled_thumbnail.as_raw().len() as f64;

        assert_eq!((decoded.source_width, decoded.source_height), (4096, 3072));
        assert_eq!((decoded.image.width(), decoded.image.height()), (512, 384));
        assert_eq!(scaled_thumbnail.dimensions(), full_thumbnail.dimensions());
        assert!(
            mean_absolute_error <= 8.0,
            "scaled JPEG mean absolute error {mean_absolute_error:.2} exceeded the fixture budget"
        );
    }

    #[test]
    #[ignore = "manual performance evidence"]
    fn benchmark_high_resolution_jpeg_preview_conversion() {
        let directory = tempdir().expect("temporary directory");
        let source_path = directory.path().join("benchmark-large.jpg");
        let source = RgbImage::from_fn(6000, 4000, |x, y| {
            Rgb([
                u8::try_from((x / 24) % 256).expect("red channel"),
                u8::try_from((y / 16) % 256).expect("green channel"),
                u8::try_from(((x + y) / 40) % 256).expect("blue channel"),
            ])
        });
        let source_file = File::create(&source_path).expect("benchmark jpeg file");
        JpegEncoder::new_with_quality(source_file, 90)
            .write_image(
                source.as_raw(),
                source.width(),
                source.height(),
                ExtendedColorType::Rgb8,
            )
            .expect("benchmark jpeg encoding");
        drop(source);
        let source_root = canonical_source_root_path(directory.path()).expect("canonical root");

        let full_started = std::time::Instant::now();
        let full = image::open(&source_path)
            .expect("full jpeg decode")
            .thumbnail(512, 512);
        let full_elapsed = full_started.elapsed();

        let scaled_started = std::time::Instant::now();
        let JpegPreviewDecode::Decoded(decoded) = decode_scaled_jpeg(
            super::super::local_files::open_source_file(&source_path, &source_root)
                .expect("open source"),
            512,
            256 * 1024 * 1024,
        )
        .expect("scaled jpeg decode") else {
            panic!("RGB fixture must use scaled decoding")
        };
        let scaled = decoded.image.thumbnail(512, 512);
        let scaled_elapsed = scaled_started.elapsed();

        assert_eq!(
            (scaled.width(), scaled.height()),
            (full.width(), full.height())
        );
        println!(
            "full_decode_resize_ms={} scaled_decode_resize_ms={} speedup={:.2}",
            full_elapsed.as_secs_f64() * 1000.0,
            scaled_elapsed.as_secs_f64() * 1000.0,
            full_elapsed.as_secs_f64() / scaled_elapsed.as_secs_f64(),
        );
    }
}
