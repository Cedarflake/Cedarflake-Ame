use super::*;
use sha2::{Digest, Sha256};

#[test]
fn distribution_pins_match_runtime_files_and_compiled_notices() {
    let distribution: serde_json::Value =
        serde_json::from_str(include_str!("../model_distribution.json")).unwrap();
    assert_eq!(distribution["package"], PACKAGE_DIRECTORY);
    assert_eq!(
        distribution["bundleDirectory"],
        format!("data/classification-models/{PACKAGE_DIRECTORY}")
    );
    let files = distribution["files"].as_array().unwrap();
    assert_eq!(files.len(), MODEL_FILES.len());
    for artifact in MODEL_FILES {
        let file = files
            .iter()
            .find(|file| file["name"] == artifact.name)
            .unwrap();
        assert_eq!(file["length"], artifact.length);
        assert_eq!(file["sha256"], artifact.digest);
    }
    let notices = distribution["notices"].as_array().unwrap();
    assert_eq!(notices.len(), NOTICES.len());
    for (name, bytes) in NOTICES {
        let file = notices.iter().find(|file| file["name"] == name).unwrap();
        assert_eq!(file["length"], bytes.len() as u64);
        assert_eq!(file["sha256"], format!("{:x}", Sha256::digest(bytes)));
    }
}

#[test]
fn text_and_person_packages_match_the_managed_models_and_attributions() {
    use super::super::vision::ModelSource;
    use crate::domain::photo_index::PhotoIndexKind;
    let distribution: serde_json::Value =
        serde_json::from_str(include_str!("../model_distribution.json")).unwrap();
    let families = distribution["photoIndexes"].as_array().unwrap();
    assert_eq!(families.len(), 2);
    for kind in [PhotoIndexKind::People, PhotoIndexKind::Text] {
        let source = ModelSource::for_kind(kind, true).unwrap();
        let family = families
            .iter()
            .find(|p| p["package"] == source.directory())
            .unwrap();
        assert_eq!(
            family["bundleDirectory"],
            format!("data/classification-models/{}", source.directory())
        );
        let entries = family["files"].as_array().unwrap();
        assert_eq!(entries.len(), source.files().len());
        for artifact in source.files() {
            let file = entries.iter().find(|f| f["name"] == artifact.name).unwrap();
            let url = format!(
                "{}/{}",
                family["baseUrl"].as_str().unwrap(),
                file["remote"].as_str().unwrap()
            );
            assert_eq!(url, source.url(artifact.name).unwrap());
            assert_eq!(file["length"], artifact.length);
            assert_eq!(file["sha256"], artifact.digest);
        }
        let notices = family["notices"].as_array().unwrap();
        for (name, bytes) in HttpsModelDownload::for_vision(source).notices() {
            let file = notices.iter().find(|f| f["name"] == name).unwrap();
            assert_eq!(file["length"], bytes.len() as u64);
            assert_eq!(file["sha256"], format!("{:x}", Sha256::digest(bytes)));
        }
    }
}

#[test]
fn bundled_preparation_only_reads_and_pins_verified_files() {
    let directory = tempfile::tempdir().unwrap();
    let models = directory.path().join("bundled");
    std::fs::create_dir(&models).unwrap();
    let artifact = Artifact {
        name: "fixture.onnx",
        length: 3,
        digest: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    };
    std::fs::write(models.join(artifact.name), b"abc").unwrap();
    for (name, bytes) in NOTICES {
        std::fs::write(models.join(name), bytes).unwrap();
    }
    let mut updates = Vec::new();
    let installation = prepare_bundled_with(
        &models,
        directory.path(),
        &[&artifact],
        &[],
        NOTICES,
        &AtomicBool::new(false),
        &mut |progress| updates.push(progress),
    )
    .unwrap();
    let installation: Box<
        dyn crate::ports::classification_model_package::PreparedClassificationModel,
    > = Box::new(installation);
    assert_eq!(installation.installation().models, models);
    assert_eq!(installation.installation().runtime, directory.path());
    assert_eq!(updates.last().unwrap().completed_bytes, 3);
    assert!(
        updates
            .iter()
            .all(|progress| progress.phase == ModelInstallationPhase::Verifying)
    );
    assert_eq!(std::fs::read_dir(&models).unwrap().count(), 3);
    assert!(std::fs::write(models.join(artifact.name), b"bad").is_err());
    drop(installation);
    std::fs::remove_file(models.join("NOTICE.txt")).unwrap();
    assert!(
        prepare_bundled_with(
            &models,
            directory.path(),
            &[&artifact],
            &[],
            NOTICES,
            &AtomicBool::new(false),
            &mut |_| {}
        )
        .is_err()
    );
    assert!(!models.join("NOTICE.txt").exists());
}
