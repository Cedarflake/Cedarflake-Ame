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
const TEXT_FILES: [&Artifact; 2] = [&DETECTOR, &READER];

#[derive(Clone, Copy)]
pub(super) enum Family {
    Text,
}

#[derive(Clone, Copy)]
pub(in crate::adapters::classification_runtime) struct ModelSource {
    pub(super) kind: Family,
    pub(super) install: bool,
}

impl ModelSource {
    pub(super) fn for_kind(kind: PhotoIndexKind, install: bool) -> Option<Self> {
        let family = match kind {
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
        }
    }
    pub fn directory(self) -> &'static str {
        match self.kind {
            Family::Text => "ppocr5-mobile-4d97c44a-5825fc7e",
        }
    }
    pub fn notice(self) -> &'static [u8] {
        match self.kind {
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
                Family::Text => url.host_str().is_some_and(|host| {
                    host == "modelscope.cn" || host.ends_with(".modelscope.cn")
                }),
            }
    }
    pub fn url(self, name: &str) -> Result<&'static str, ScanError> {
        if self.install && self.files().iter().any(|file| file.name == name) {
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
        Err(ScanError::new(
            "photo_index_models_missing",
            "Choose Download to install the required models",
        ))
    }
}
