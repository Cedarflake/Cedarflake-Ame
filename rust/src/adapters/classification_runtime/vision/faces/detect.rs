use super::super::RuntimeError;
use super::{Candidate, Landmark};
use crate::domain::photo_people::MAX_FACES;
use image::{RgbImage, imageops};
use ort::{
    session::{Session, SessionOutputs},
    value::Tensor,
};

const EDGE: usize = 640;
const SCORE: f32 = 0.85;
const OVERLAP: f32 = 0.3;

pub(super) fn detect(
    session: &mut Session,
    image: &RgbImage,
) -> Result<Vec<Candidate>, RuntimeError> {
    let (w, h) = image.dimensions();
    if w.min(h) < 16 {
        return Ok(Vec::new());
    }
    let scale = EDGE as f32 / w.max(h) as f32;
    let width = (w as f32 * scale).round().clamp(1.0, EDGE as f32) as u32;
    let height = (h as f32 * scale).round().clamp(1.0, EDGE as f32) as u32;
    let resized = imageops::resize(image, width, height, imageops::FilterType::Triangle);
    let mut input = vec![0_f32; EDGE * EDGE * 3];
    for (x, y, pixel) in resized.enumerate_pixels() {
        let offset = y as usize * EDGE + x as usize;
        for c in 0..3 {
            input[c * EDGE * EDGE + offset] = f32::from(pixel[2 - c]);
        }
    }
    let tensor =
        Tensor::from_array(([1, 3, EDGE, EDGE], input)).map_err(|_| RuntimeError::Inference)?;
    let outputs = session
        .run(ort::inputs![tensor])
        .map_err(|_| RuntimeError::Inference)?;
    let mut proposals = Vec::new();
    for stride in [8, 16, 32] {
        collect(
            &outputs,
            stride,
            width as f32,
            height as f32,
            &mut proposals,
        )?;
    }
    proposals.sort_unstable_by(|a, b| b.score.total_cmp(&a.score));
    let mut selected: Vec<Candidate> = Vec::new();
    for candidate in proposals {
        if selected
            .iter()
            .any(|item| overlap(item.rect, candidate.rect) > OVERLAP)
        {
            continue;
        }
        selected.push(candidate);
        if selected.len() == MAX_FACES {
            break;
        }
    }
    Ok(selected)
}

fn collect(
    outputs: &SessionOutputs<'_>,
    stride: usize,
    width: f32,
    height: f32,
    proposals: &mut Vec<Candidate>,
) -> Result<(), RuntimeError> {
    let edge = EDGE / stride;
    let plane = |name: &str, channels: i64| -> Result<&[f32], RuntimeError> {
        let (shape, values) = outputs
            .get(format!("{name}_{stride}"))
            .ok_or(RuntimeError::Inference)?
            .try_extract_tensor::<f32>()
            .map_err(|_| RuntimeError::Inference)?;
        if shape.as_ref() != [1, (edge * edge) as i64, channels] {
            return Err(RuntimeError::Inference);
        }
        Ok(values)
    };
    let classes = plane("cls", 1)?;
    let objects = plane("obj", 1)?;
    let boxes = plane("bbox", 4)?;
    let points = plane("kps", 10)?;
    for i in 0..edge * edge {
        let score = (classes[i].clamp(0., 1.) * objects[i].clamp(0., 1.)).sqrt();
        if !score.is_finite() {
            return Err(RuntimeError::Inference);
        }
        if score < SCORE {
            continue;
        }
        let col = (i % edge) as f32;
        let row = (i / edge) as f32;
        let step = stride as f32;
        let b = &boxes[4 * i..4 * i + 4];
        let x = (col + b[0]) * step;
        let y = (row + b[1]) * step;
        let half_w = b[2].exp() * step / 2.;
        let half_h = b[3].exp() * step / 2.;
        if ![x, y, half_w, half_h].iter().all(|n| n.is_finite()) {
            return Err(RuntimeError::Inference);
        }
        let left = (x - half_w).max(0.);
        let top = (y - half_h).max(0.);
        let right = (x + half_w).min(width);
        let bottom = (y + half_h).min(height);
        if (right - left).min(bottom - top) < 20. {
            continue;
        }
        let landmarks = std::array::from_fn(|j| Landmark {
            x: (col + points[10 * i + j * 2]) * step / width,
            y: (row + points[10 * i + j * 2 + 1]) * step / height,
        });
        if landmarks
            .iter()
            .any(|p| !(0.0..=1.0).contains(&p.x) || !(0.0..=1.0).contains(&p.y))
        {
            continue;
        }
        proposals.push(Candidate {
            score,
            rect: [left / width, top / height, right / width, bottom / height],
            landmarks,
        });
    }
    Ok(())
}

fn overlap([x, y, r, b]: [f32; 4], [u, v, s, t]: [f32; 4]) -> f32 {
    let intersection = (r.min(s) - x.max(u)).max(0.) * (b.min(t) - y.max(v)).max(0.);
    intersection / ((r - x) * (b - y) + (s - u) * (t - v) - intersection)
}
