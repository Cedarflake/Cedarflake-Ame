use std::collections::BTreeSet;

use super::{EncoderBackend, binaries, manifest};

#[test]
fn runtime_distributions_include_platform_binaries_and_redistribution_notices() {
    for (platform, cpu, gpu, provenance) in [
        (
            "windows-x64",
            include_str!("distribution.json"),
            include_str!("accelerator_distribution.json"),
            &["VERSION_NUMBER", "GIT_COMMIT_ID"][..],
        ),
        (
            "windows-arm64",
            include_str!("distribution.arm64.json"),
            include_str!("accelerator_distribution.arm64.json"),
            &["Microsoft.ML.OnnxRuntime.nuspec"][..],
        ),
    ] {
        let cpu_files = [
            "onnxruntime.dll",
            "onnxruntime_providers_shared.dll",
            "LICENSE",
            "Privacy.md",
            "ThirdPartyNotices.txt",
        ];
        let gpu_files = [
            "onnxruntime.dll",
            "onnxruntime_providers_shared.dll",
            "DirectML.dll",
            "LICENSE-ONNXRuntime.txt",
            "Privacy.md",
            "ThirdPartyNotices-ONNXRuntime.txt",
            "LICENSE-DirectML.txt",
            "LICENSE-CODE-DirectML.txt",
            "ThirdPartyNotices-DirectML.txt",
        ];
        for (json, directory, expected) in [
            (
                cpu,
                "data/classification-runtime",
                [cpu_files.as_slice(), provenance].concat(),
            ),
            (gpu, "data/classification-accelerator", gpu_files.to_vec()),
        ] {
            let distribution: serde_json::Value = serde_json::from_str(json).unwrap();
            assert_eq!(distribution["schema"], 1);
            assert_eq!(distribution["platform"], platform);
            assert_eq!(distribution["bundleDirectory"], directory);
            let files = distribution["files"].as_array().unwrap();
            let names: BTreeSet<_> = files.iter().map(|f| f["name"].as_str().unwrap()).collect();
            assert_eq!(files.len(), names.len());
            assert_eq!(names, expected.into_iter().collect());
        }
    }
}

#[cfg(windows)]
#[test]
fn switching_architectures_recognizes_prior_runs_and_separates_native_features() {
    use crate::domain::image_features::{AnalysisRevision, ModelCompatibility, image_feature_key};

    let factory = super::LocalClassificationEncoderFactory::default();
    for backend in [
        EncoderBackend::Cpu,
        EncoderBackend::DirectMl { device_id: 0 },
    ] {
        let x64 = manifest::pipeline(&binaries::X64, backend);
        let arm64 = manifest::pipeline(&binaries::ARM64, backend);
        assert!(factory.recognizes_model(x64));
        assert!(factory.recognizes_model(arm64));
        assert_eq!(
            x64.image_identity().embedding_space,
            arm64.image_identity().embedding_space
        );
        assert_ne!(
            x64.image_identity().pipeline,
            arm64.image_identity().pipeline
        );
        assert_ne!(x64.text_identity().pipeline, arm64.text_identity().pipeline);
        for runtime in [&*binaries::X64, &*binaries::ARM64] {
            let previous = manifest::legacy_pipeline(runtime, backend);
            let current = manifest::pipeline(runtime, backend);
            assert!(factory.recognizes_model(previous));
            assert_eq!(previous.image_identity(), current.image_identity());
            assert_eq!(previous.dimensions(), current.dimensions());
            assert_ne!(previous.text_identity(), current.text_identity());
            assert_eq!(
                image_feature_key(previous, "fixture-v1", &[1; 32], 42),
                image_feature_key(current, "fixture-v1", &[1; 32], 42)
            );
            let unknown = ModelCompatibility::new(
                current.image_identity().embedding_space,
                current.image_identity().pipeline,
                AnalysisRevision::from_bytes([0; 32]),
                current.dimensions(),
            )
            .unwrap();
            assert!(!factory.recognizes_model(unknown));
        }
    }
}

#[test]
fn text_normalization_upgrade_reuses_images_without_reusing_old_text_features() {
    use crate::adapters::SqliteClassificationFeatureCache;
    use crate::domain::classification::{
        ClassificationContent, ClassificationRecordId, ClassificationRevision, Embedding,
        ImageFeature, TextFeature,
    };
    use crate::ports::classification_features::ClassificationFeatureRepository;

    let previous = manifest::legacy_pipeline(&binaries::X64, EncoderBackend::Cpu);
    let current = manifest::pipeline(&binaries::X64, EncoderBackend::Cpu);
    let directory = tempfile::tempdir().unwrap();
    let mut cache = SqliteClassificationFeatureCache::open(directory.path()).unwrap();
    let content = ClassificationContent {
        scheme: ClassificationRecordId::new("fixture-v1".into()).unwrap(),
        digest: [1; 32],
        byte_length: 42,
    };
    let image = ImageFeature {
        identity: previous.image_identity(),
        embedding: Embedding::normalized(vec![1.0; previous.dimensions()]).unwrap(),
    };
    let text = TextFeature {
        identity: previous.text_identity(),
        description: ClassificationRevision::description("A cat"),
        embedding: image.embedding.clone(),
    };
    cache
        .store_image_feature(previous, &content, &image)
        .unwrap();
    cache.store_text_feature(previous, &text).unwrap();
    assert_eq!(
        cache.load_image_feature(current, &content).unwrap(),
        Some(image)
    );
    assert_eq!(
        cache.load_text_feature(current, text.description).unwrap(),
        None
    );

    let replacement = TextFeature {
        identity: current.text_identity(),
        description: text.description,
        embedding: Embedding::normalized(vec![-1.0; current.dimensions()]).unwrap(),
    };
    cache.store_text_feature(current, &replacement).unwrap();
    assert_eq!(
        cache.load_text_feature(current, text.description).unwrap(),
        Some(replacement)
    );
    assert_eq!(
        cache.load_text_feature(previous, text.description).unwrap(),
        Some(text)
    );
}
