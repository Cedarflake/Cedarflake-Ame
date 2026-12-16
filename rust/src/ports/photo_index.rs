use crate::domain::exact_duplicates::FingerprintCandidate;
use crate::domain::photo_index::{
    IndexKey, PhotoIndexKind, PhotoIndexProgress, PhotoObservation, PhotoText,
};
use crate::domain::{AssetLocationView, ScanError};
use std::sync::atomic::AtomicBool;

pub(crate) trait PhotoIndexStore {
    fn index_enabled(&self, kind: PhotoIndexKind) -> Result<bool, ScanError>;
    fn set_index_enabled(
        &mut self,
        kind: PhotoIndexKind,
        enabled: bool,
        clear: bool,
    ) -> Result<(), ScanError>;
    fn index_counts(&self, kind: PhotoIndexKind) -> Result<PhotoIndexProgress, ScanError>;
    fn index_page(
        &self,
        kind: PhotoIndexKind,
        priority: bool,
        after: i64,
    ) -> Result<Vec<IndexKey>, ScanError>;
    fn index_candidate(
        &self,
        kind: PhotoIndexKind,
        location: &str,
    ) -> Result<Option<FingerprintCandidate>, ScanError>;
    fn record_observation(
        &mut self,
        kind: PhotoIndexKind,
        run: &str,
        location: &AssetLocationView,
        observation: Result<&PhotoObservation, &str>,
    ) -> Result<Option<u64>, ScanError>;
    fn photo_text(&self, location: &str, generation: u64) -> Result<Option<PhotoText>, ScanError>;
    fn place_counts(&self, cursor: u64, offset: u32) -> Result<Vec<(u32, u64)>, ScanError>;
    fn photo_coordinates(
        &self,
        location: &str,
        generation: u64,
    ) -> Result<Option<crate::domain::photo_place::PhotoCoordinates>, ScanError>;
    fn retry_skipped(&mut self, kind: PhotoIndexKind) -> Result<(), ScanError>;
    fn discard_retired(&mut self, kind: PhotoIndexKind) -> Result<usize, ScanError>;
}

pub(crate) trait PhotoAnalyzer {
    type Proof;
    fn revalidate(&self, candidate: &FingerprintCandidate) -> Result<Self::Proof, ScanError>;
    fn ensure_ready(
        &mut self,
        install: bool,
        cancel: &AtomicBool,
        progress: &mut dyn FnMut(u64, u64),
    ) -> Result<(), ScanError>;
    fn analyze(
        &mut self,
        candidate: &FingerprintCandidate,
        cancel: &AtomicBool,
    ) -> Result<PhotoObservation, ScanError>;
}
