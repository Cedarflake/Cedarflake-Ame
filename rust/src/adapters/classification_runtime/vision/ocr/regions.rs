const MAX_LINES: usize = 128;

pub(super) fn detect(scores: &[f32], width: usize, height: usize) -> Vec<[f32; 4]> {
    let mut active: Vec<_> = scores.iter().map(|&p| p > 0.3).collect();
    let mut regions = Vec::new();
    let mut stack = Vec::new();
    for seed in 0..scores.len() {
        if !active[seed] {
            continue;
        }
        active[seed] = false;
        stack.push(seed);
        let (mut left, mut top, mut right, mut bottom) = (width, height, 0, 0);
        let mut sum = 0.;
        let mut count = 0;
        while let Some(index) = stack.pop() {
            let (x, y) = (index % width, index / width);
            sum += scores[index];
            count += 1;
            left = left.min(x);
            top = top.min(y);
            right = right.max(x + 1);
            bottom = bottom.max(y + 1);
            for row in y.saturating_sub(1)..=(y + 1).min(height - 1) {
                for col in x.saturating_sub(1)..=(x + 1).min(width - 1) {
                    let offset = row * width + col;
                    if active[offset] {
                        active[offset] = false;
                        stack.push(offset);
                    }
                }
            }
        }
        let edge = (bottom - top).min(right - left);
        if edge < 3 || count < 12 || sum < count as f32 * 0.5 {
            continue;
        }
        // Expand the detector's shrunken center region to include strokes and diacritics.
        let pad = edge.div_ceil(2);
        let rect = [
            left.saturating_sub(pad) as f32 / width as f32,
            top.saturating_sub(pad) as f32 / height as f32,
            (right + pad).min(width) as f32 / width as f32,
            (bottom + pad).min(height) as f32 / height as f32,
        ];
        regions.push(rect);
        if regions.len() == MAX_LINES {
            break;
        }
    }
    regions.sort_by(|a, b| a[1].total_cmp(&b[1]));
    let mut start = 0;
    while start < regions.len() {
        let row = regions[start];
        let threshold = row[1] + (row[3] - row[1]) * 0.4;
        let count = regions[start..].partition_point(|r| r[1] <= threshold);
        regions[start..start + count].sort_by(|a, b| a[0].total_cmp(&b[0]));
        start += count;
    }
    regions
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn photo_index_detect_ignores_noise_clips_and_orders_lines() {
        let mut pixels = vec![0.; 32 * 20];
        pixels[18] = 1.;
        for (x, y) in [(0, 1), (19, 0), (0, 16)] {
            for row in y..y + 4 {
                pixels[row * 32 + x..row * 32 + x + 9].fill(0.92);
            }
        }
        let rows = detect(&pixels, 32, 20);
        assert_eq!(rows.len(), 3);
        assert_eq!(rows[0][0], 0.0);
        assert!(rows[1][0] > 0.4);
        assert_eq!(rows[2][3], 1.);
    }
}
