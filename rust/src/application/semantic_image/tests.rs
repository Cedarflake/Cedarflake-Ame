use std::sync::atomic::Ordering;

use crate::domain::image_features::{AnalysisRevision, ModelCompatibility, TextFeature};
use crate::ports::classification_analysis::ReferenceImagePixels;

use super::*;

struct Lease {
    decodes: usize,
    framed: bool,
}

impl ClassificationImageLease for Lease {
    fn prepare_pixels(&mut self, _: &AtomicBool) -> Result<Vec<f32>, ScanError> {
        panic!("reference preparation must share one decode for both views")
    }

    fn prepare_reference_pixels(
        &mut self,
        _: &AtomicBool,
    ) -> Result<ReferenceImagePixels, ScanError> {
        self.decodes += 1;
        Ok(ReferenceImagePixels {
            whole: vec![1.0, 0.0],
            content: self.framed.then(|| vec![0.0, 1.0]),
        })
    }

    fn revalidate(&self) -> Result<(), ScanError> {
        Ok(())
    }
}

#[derive(Default)]
struct Encoder {
    inputs: Vec<Vec<f32>>,
    cancel_on: Option<usize>,
}

impl ImageFeatureEncoding for Encoder {
    fn compatibility(&self) -> ModelCompatibility {
        let revision = AnalysisRevision::from_bytes([1; 32]);
        ModelCompatibility::new(revision, revision, revision, 2).unwrap()
    }

    fn encode_prepared_image(
        &mut self,
        pixels: &[f32],
        cancelled: &AtomicBool,
    ) -> Result<ImageFeature, ScanError> {
        self.inputs.push(pixels.to_vec());
        if self.cancel_on == Some(self.inputs.len()) {
            cancelled.store(true, Ordering::Release);
        }
        Ok(ImageFeature {
            identity: self.compatibility().image_identity(),
            embedding: Embedding::normalized(pixels.to_vec()).unwrap(),
        })
    }

    fn encode_description(&mut self, _: &str, _: &AtomicBool) -> Result<TextFeature, ScanError> {
        panic!("image queries do not encode text")
    }

    fn finish_descriptions(&mut self) -> Result<(), ScanError> {
        panic!("image queries do not own a description batch")
    }
}

#[test]
fn reference_views_share_one_decode_and_keep_the_cached_whole_image_feature() {
    for framed in [false, true] {
        for cached in [false, true] {
            let mut lease = Lease { decodes: 0, framed };
            let mut encoder = Encoder::default();
            let whole = ImageFeature {
                identity: encoder.compatibility().image_identity(),
                embedding: Embedding::normalized(vec![1.0, 0.0]).unwrap(),
            };
            let result = reference_features(
                &mut lease,
                &mut encoder,
                cached.then(|| whole.clone()),
                &AtomicBool::new(false),
            )
            .unwrap();
            assert_eq!(lease.decodes, 1);
            assert_eq!(result.whole, whole);
            assert_eq!(
                result.content,
                framed.then(|| Embedding::normalized(vec![0.0, 1.0]).unwrap())
            );
            let mut expected = Vec::new();
            if !cached {
                expected.push(vec![1.0, 0.0]);
            }
            if framed {
                expected.push(vec![0.0, 1.0]);
            }
            assert_eq!(encoder.inputs, expected);
        }
    }
}

#[test]
fn cancelling_a_reference_encoder_discards_late_features_and_stops_the_next_view() {
    for cancel_on in [1, 2] {
        let mut lease = Lease {
            decodes: 0,
            framed: true,
        };
        let mut encoder = Encoder {
            cancel_on: Some(cancel_on),
            ..Default::default()
        };
        let result = reference_features(&mut lease, &mut encoder, None, &AtomicBool::new(false));
        assert!(matches!(result, Err(error) if error.code == "semantic_cancelled"));
        assert_eq!(encoder.inputs.len(), cancel_on);
    }
    let mut lease = Lease {
        decodes: 0,
        framed: true,
    };
    let mut encoder = Encoder::default();
    assert!(reference_features(&mut lease, &mut encoder, None, &AtomicBool::new(true)).is_err());
    assert_eq!(lease.decodes, 0);
    assert!(encoder.inputs.is_empty());
}
