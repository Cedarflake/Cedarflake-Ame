mod detect;

use super::RuntimeError;
use crate::domain::photo_people::{FEATURES, FaceEvidence};
use image::{RgbImage, imageops};
use ort::{session::Session, value::Tensor};

const SIDE: usize = 112;
const SAMPLE: [(f32, f32); 5] = [
    (38.2946, 51.6963),
    (73.5318, 51.5014),
    (56.0252, 71.7366),
    (41.5493, 92.3655),
    (70.7299, 92.2041),
];

struct Candidate {
    rect: [f32; 4],
    landmarks: [Landmark; 5],
    score: f32,
}
#[derive(Clone, Copy)]
struct Landmark {
    x: f32,
    y: f32,
}

pub(super) struct FaceReader {
    detect: Session,
    describe: Session,
}

impl FaceReader {
    pub(super) fn new(detect: Session, describe: Session) -> Self {
        Self { detect, describe }
    }

    pub(super) fn read(&mut self, image: &RgbImage) -> Result<Vec<FaceEvidence>, RuntimeError> {
        let mut faces = Vec::new();
        for candidate in detect::detect(&mut self.detect, image)? {
            let Some(input) = align(image, candidate.landmarks) else {
                continue;
            };
            let tensor = Tensor::from_array(([1, 3, SIDE, SIDE], input))
                .map_err(|_| RuntimeError::Inference)?;
            let outputs = self
                .describe
                .run(ort::inputs![tensor])
                .map_err(|_| RuntimeError::Inference)?;
            let (shape, features) = outputs
                .get("fc1")
                .ok_or(RuntimeError::Inference)?
                .try_extract_tensor::<f32>()
                .map_err(|_| RuntimeError::Inference)?;
            if shape.as_ref() != [1, FEATURES as i64] {
                return Err(RuntimeError::Inference);
            }
            let length = features.iter().map(|v| v * v).sum::<f32>().sqrt();
            if !length.is_finite() || length <= f32::EPSILON {
                return Err(RuntimeError::Inference);
            }
            faces.push(FaceEvidence {
                rect: candidate.rect,
                person: None,
                confidence: candidate.score,
                features: features.iter().map(|&v| v / length).collect(),
            });
        }
        Ok(faces)
    }
}

fn center(points: &[(f32, f32); 5]) -> (f32, f32) {
    let (x, y) = points
        .iter()
        .fold((0., 0.), |(x, y), (u, v)| (x + u, y + v));
    (x / 5., y / 5.)
}

// Fit one rotation, translation and scale to the eyes, nose and mouth.
// Inverse sampling keeps the input square filled without stretching a face.
fn align(image: &RgbImage, landmarks: [Landmark; 5]) -> Option<Vec<f32>> {
    let points = landmarks.map(|p| (p.x * image.width() as f32, p.y * image.height() as f32));
    let (xc, yc) = center(&points);
    let (uc, vc) = center(&SAMPLE);
    let (mut dot, mut cross, mut variance) = (0., 0., 0.);
    for ((x, y), (u, v)) in points.into_iter().zip(SAMPLE) {
        let (x, y, u, v) = (x - xc, y - yc, u - uc, v - vc);
        dot += x * u + y * v;
        cross += x * v - y * u;
        variance += x * x + y * y;
    }
    let denominator = dot * dot + cross * cross;
    if variance <= 1. || denominator <= f32::EPSILON {
        return None;
    }
    let a = dot * variance / denominator;
    let b = cross * variance / denominator;
    let mut pixels = vec![0.; 3 * SIDE * SIDE];
    for y in 0..SIDE {
        for x in 0..SIDE {
            let (u, v) = (x as f32 - uc, y as f32 - vc);
            let sx = xc + a * u + b * v;
            let sy = yc - b * u + a * v;
            let Some(rgb) = imageops::interpolate_bilinear(image, sx, sy) else {
                continue;
            };
            for c in 0..3 {
                pixels[c * SIDE * SIDE + y * SIDE + x] = f32::from(rgb[c]);
            }
        }
    }
    Some(pixels)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn people_alignment_preserves_rgb_and_corrects_rotation_and_scale() {
        let image = RgbImage::from_fn(240, 240, |x, y| image::Rgb([x as u8, y as u8, 18]));
        let points = SAMPLE.map(|(u, v)| Landmark {
            x: (230. - 2. * v) / 240.,
            y: (2. * u + 6.) / 240.,
        });
        let aligned = align(&image, points).unwrap();
        let at = 60 * SIDE + 34;
        assert_eq!(aligned[at], 110.);
        assert_eq!(aligned[at + SIDE * SIDE], 74.);
        assert_eq!(aligned[at + 2 * SIDE * SIDE], 18.);
        assert!(align(&image, [Landmark { x: 0.5, y: 0.5 }; 5]).is_none());
    }
}
