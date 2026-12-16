mod regions;

use super::RuntimeError;
use crate::domain::photo_index::PhotoTextLine;
use image::{
    RgbImage,
    imageops::{self, FilterType},
};
use ort::{session::Session, value::Tensor};

pub(super) struct TextReader {
    detect: Session,
    recognize: Session,
    symbols: Vec<String>,
}

impl TextReader {
    pub(super) fn new(detect: Session, recognize: Session) -> Result<Self, RuntimeError> {
        let labels = recognize
            .metadata()
            .map_err(|_| RuntimeError::Configuration)?
            .custom("character")
            .ok_or(RuntimeError::Configuration)?;
        let symbols = std::iter::once("")
            .chain(labels.lines())
            .chain([" "])
            .map(String::from)
            .collect();
        Ok(Self {
            detect,
            recognize,
            symbols,
        })
    }

    pub(super) fn read(&mut self, image: &RgbImage) -> Result<Vec<PhotoTextLine>, RuntimeError> {
        let scale = 960.0 / image.width().max(image.height()) as f32;
        let dimension = |n: u32| ((n as f32 * scale / 32.0).round() as u32).clamp(1, 30) * 32;
        let (w, h) = (dimension(image.width()), dimension(image.height()));
        let input = bgr_tensor(image, w, h, w)?;
        let rows = {
            let output = self
                .detect
                .run(ort::inputs![input])
                .map_err(|_| RuntimeError::Inference)?;
            let (shape, pixels) = output[0]
                .try_extract_tensor::<f32>()
                .map_err(|_| RuntimeError::Inference)?;
            if shape.as_ref() != [1, 1, i64::from(h), i64::from(w)] {
                return Err(RuntimeError::Inference);
            }
            regions::detect(pixels, w as usize, h as usize)
        };
        let mut lines = Vec::new();
        let mut budget = 32768;
        for region in rows {
            let [left, top, right, bottom] = region;
            let x = (left * image.width() as f32) as u32;
            let y = (top * image.height() as f32) as u32;
            let x2 = ((right * image.width() as f32).ceil() as u32).min(image.width());
            let y2 = ((bottom * image.height() as f32).ceil() as u32).min(image.height());
            if x + 2 >= x2 || y + 2 >= y2 {
                continue;
            }
            let crop = imageops::crop_imm(image, x, y, x2 - x, y2 - y).to_image();
            let crop = if crop.height() * 2 > crop.width() * 3 {
                imageops::rotate270(&crop)
            } else {
                crop
            };
            if let Some((text, confidence)) = self.line(&crop)? {
                if text.len() > budget {
                    break;
                }
                budget -= text.len();
                lines.push(PhotoTextLine {
                    text,
                    confidence,
                    left,
                    top,
                    right,
                    bottom,
                });
            }
        }
        Ok(lines)
    }

    fn line(&mut self, crop: &RgbImage) -> Result<Option<(String, f32)>, RuntimeError> {
        let width = (48 * crop.width()).div_ceil(crop.height()).clamp(8, 1024);
        let input = bgr_tensor(crop, width, 48, width.max(320))?;
        let output = self
            .recognize
            .run(ort::inputs![input])
            .map_err(|_| RuntimeError::Inference)?;
        let (shape, scores) = output[0]
            .try_extract_tensor::<f32>()
            .map_err(|_| RuntimeError::Inference)?;
        let [1, _, classes] = *shape.as_ref() else {
            return Err(RuntimeError::Inference);
        };
        if classes != self.symbols.len() as i64 {
            return Err(RuntimeError::Configuration);
        }
        Ok(decode(&self.symbols, scores))
    }
}

fn bgr_tensor(
    source: &RgbImage,
    width: u32,
    height: u32,
    stride: u32,
) -> Result<Tensor<f32>, RuntimeError> {
    let resized = imageops::resize(source, width, height, FilterType::Triangle);
    let plane = (stride * height) as usize;
    let mut pixels = vec![0f32; 3 * plane];
    for (x, y, pixel) in resized.enumerate_pixels() {
        let index = (y * stride + x) as usize;
        for channel in 0..3 {
            pixels[index + plane * channel] = f32::from(pixel[2 - channel]) / 127.5 - 1.;
        }
    }
    Tensor::from_array(([1, 3, height as usize, stride as usize], pixels))
        .map_err(|_| RuntimeError::Inference)
}

// In CTC a blank separates two occurrences of the same character.
fn decode(symbols: &[String], scores: &[f32]) -> Option<(String, f32)> {
    let (mut last, mut count, mut sum) = (0, 0, 0.0);
    let mut text = String::new();
    for step in scores.chunks_exact(symbols.len()) {
        let (id, &score) = step
            .iter()
            .enumerate()
            .max_by(|(_, a), (_, b)| a.total_cmp(b))?;
        if id != 0 && id != last {
            sum += score;
            count += 1;
            text.push_str(&symbols[id]);
        }
        last = id;
    }
    let text = text.trim();
    if count == 0 || text.is_empty() || text.len() > 2048 || text.chars().any(char::is_control) {
        return None;
    }
    let confidence = sum / count as f32;
    (0.5..=1.0001)
        .contains(&confidence)
        .then(|| (text.to_owned(), confidence.min(1.0)))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn photo_index_decode_preserves_repeated_symbols_only_after_blank() {
        let labels = [String::new(), "猫".to_owned(), "A".to_owned()];
        let scores = [0., 1., 0., 0., 1., 0., 1., 0., 0., 0., 1., 0., 0., 0., 1.];
        assert_eq!(decode(&labels, &scores), Some(("猫猫A".to_owned(), 1.)));
        assert_eq!(decode(&labels, &[0.3, 0.4, 0.3]), None);
    }
}
