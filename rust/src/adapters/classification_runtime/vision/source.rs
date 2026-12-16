use super::super::manifest::Artifact;
use crate::domain::{ScanError, photo_index::PhotoIndexKind};
use reqwest::Url;

pub(super) const DETECTOR: Artifact = Artifact {
    name: "ch_PP-OCRv5_det_mobile.onnx",
    length: 4819576,
    digest: "4d97c44a20d30a81aad087d6a396b08f786c4635742afc391f6621f5c6ae78ae",
};
pub(super) const READER: Artifact = Artifact {
    name: "ch_PP-OCRv5_rec_mobile.onnx",
    length: 16631306,
    digest: "5825fc7ebf84ae7a412be049820b4d86d77620f204a041697b0494669b1742c5",
};
pub(super) const YUNET: Artifact = Artifact {
    name: "face_detection_yunet_2023mar.onnx",
    length: 232589,
    digest: "8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4",
};
pub(super) const SFACE: Artifact = Artifact {
    name: "face_recognition_sface_2021dec_int8.onnx",
    length: 9896933,
    digest: "2b0e941e6f16cc048c20aee0c8e31f569118f65d702914540f7bfdc14048d78a",
};
const PEOPLE_FILES: [&Artifact; 2] = [&YUNET, &SFACE];
const YUNET_URL: &str = "https://media.githubusercontent.com/media/opencv/opencv_zoo/48b10fa505aeb51fbd127fc60a5c660040e823b7/models/face_detection_yunet/face_detection_yunet_2023mar.onnx";
const SFACE_URL: &str = "https://media.githubusercontent.com/media/opencv/opencv_zoo/48b10fa505aeb51fbd127fc60a5c660040e823b7/models/face_recognition_sface/face_recognition_sface_2021dec_int8.onnx";
const TEXT_FILES: [&Artifact; 2] = [&DETECTOR, &READER];

#[derive(Clone, Copy)]
pub(super) enum Family {
    People,
    Text,
}

#[derive(Clone, Copy)]
pub(in crate::adapters::classification_runtime) struct ModelSource {
    pub(super) kind: Family,
    pub(super) install: bool,
}

impl ModelSource {
    pub fn for_kind(kind: PhotoIndexKind, install: bool) -> Option<Self> {
        let family = match kind {
            PhotoIndexKind::People => Family::People,
            PhotoIndexKind::Text => Family::Text,
            PhotoIndexKind::Quality | PhotoIndexKind::Places => return None,
        };
        Some(Self {
            kind: family,
            install,
        })
    }
    pub fn files(self) -> &'static [&'static Artifact] {
        match self.kind {
            Family::Text => &TEXT_FILES,
            Family::People => &PEOPLE_FILES,
        }
    }
    pub fn directory(self) -> &'static str {
        match self.kind {
            Family::People => "yunet-sface-8f2383e4-2b0e941e",
            Family::Text => "ppocr5-mobile-4d97c44a-5825fc7e",
        }
    }
    pub fn notice(self) -> &'static [u8] {
        match self.kind {
            Family::People => include_bytes!("people-notice.txt"),
            Family::Text => include_bytes!("NOTICE.txt"),
        }
    }
    pub fn allows(self, url: &Url) -> bool {
        self.install
            && url.scheme() == "https"
            && url.username().is_empty()
            && url.password().is_none()
            && url.port_or_known_default() == Some(443)
            && match self.kind {
                Family::People => [YUNET_URL, SFACE_URL].contains(&url.as_str()),
                Family::Text => url.host_str().is_some_and(|host| {
                    host == "modelscope.cn" || host.ends_with(".modelscope.cn")
                }),
            }
    }
    // Inspect names only. Preparing a download would open and modify resumable files
    // before the user decides whether to install the model.
    pub(super) fn needs_download(self, models: &std::path::Path) -> Result<bool, ScanError> {
        let namespace =
            crate::adapters::PreviewCacheNamespace::open(&models.join(self.directory()))?;
        let Some(root) = namespace.root() else {
            return Ok(true);
        };
        for file in self.files() {
            match std::fs::symlink_metadata(root.join(file.name)) {
                Ok(_) => {}
                Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(true),
                Err(error) => {
                    return Err(ScanError::new("photo_index_unavailable", error.to_string()));
                }
            }
        }
        Ok(false)
    }

    pub fn url(self, name: &str) -> Result<&'static str, ScanError> {
        if self.install && self.files().iter().any(|file| file.name == name) {
            if name == YUNET.name {
                return Ok(YUNET_URL);
            }
            if name == SFACE.name {
                return Ok(SFACE_URL);
            }
            if name == DETECTOR.name {
                return Ok(
                    "https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/v3.10.0/onnx/PP-OCRv5/det/ch_PP-OCRv5_det_mobile.onnx",
                );
            }
            if name == READER.name {
                return Ok(
                    "https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/v3.10.0/onnx/PP-OCRv5/rec/ch_PP-OCRv5_rec_mobile.onnx",
                );
            }
        }
        Err(self.missing())
    }

    pub(super) fn missing(self) -> ScanError {
        ScanError::new(
            "photo_index_models_missing",
            "Choose Download to install the required models",
        )
    }
}

#[test]
fn people_models_require_explicit_install_and_exact_sources() {
    let quiet = ModelSource::for_kind(PhotoIndexKind::People, false).unwrap();
    let enabled = ModelSource::for_kind(PhotoIndexKind::People, true).unwrap();
    for file in enabled.files() {
        assert!(quiet.url(file.name).is_err());
        let url = Url::parse(enabled.url(file.name).unwrap()).unwrap();
        assert!(enabled.allows(&url));
        assert!(!quiet.allows(&url));
        assert!(!enabled.allows(&url.join("other.onnx").unwrap()));
        assert!(!enabled.allows(&Url::parse(&url.as_str().replace("https:", "http:")).unwrap()));
    }
    assert!(enabled.url(READER.name).is_err());
}
#[cfg(windows)]
#[test]
fn checking_for_models_does_not_create_downloads_or_change_partial_files() {
    let tmp = tempfile::tempdir().unwrap();
    let source = ModelSource::for_kind(PhotoIndexKind::Text, false).unwrap();
    assert!(source.needs_download(tmp.path()).unwrap());
    let root = tmp.path().join(source.directory());
    assert!(!root.exists());
    std::fs::create_dir(&root).unwrap();
    let partial = root.join("download.partial");
    std::fs::write(&partial, b"pending").unwrap();
    std::fs::write(root.join(DETECTOR.name), b"present").unwrap();
    assert!(source.needs_download(tmp.path()).unwrap());
    assert_eq!(std::fs::read(&partial).unwrap(), b"pending");
    assert_eq!(std::fs::read_dir(&root).unwrap().count(), 2);
}
