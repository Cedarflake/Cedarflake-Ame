use crate::domain::exact_duplicates::FingerprintCandidate;
use crate::domain::photo_index::{
    IndexKey, IndexPolicy, PhotoIndexKind, PhotoIndexProgress, PhotoObservation, PhotoText,
};
use crate::domain::{AssetLocationView, ScanError};
use std::sync::atomic::AtomicBool;

use crate::domain::photo_people::{PhotoPeoplePage, Reference};

pub(crate) struct PlaceSummary {
    pub area_id: u32,
    pub files: u64,
    pub cover: AssetLocationView,
}

pub(crate) trait PeopleStore {
    fn references(&self, features: &[f32]) -> Result<Vec<Reference>, ScanError>;
    fn people(&self, cursor: u64, offset: u32) -> Result<PhotoPeoplePage, ScanError>;
    fn rename_person(&mut self, id: u64, revision: u64, name: &str) -> Result<u64, ScanError>;
}

pub(crate) trait PhotoIndexStore: PeopleStore {
    fn index_enabled(&self, policy: IndexPolicy) -> Result<bool, ScanError>;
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
        policy: IndexPolicy,
        run: &str,
        location: &AssetLocationView,
        observation: Result<&PhotoObservation, &str>,
    ) -> Result<Option<u64>, ScanError>;
    fn photo_text(&self, location: &str, generation: u64) -> Result<Option<PhotoText>, ScanError>;
    fn place_summaries(&self, cursor: u64, offset: u32) -> Result<Vec<PlaceSummary>, ScanError>;
    fn photo_coordinates(
        &self,
        location: &str,
        generation: u64,
    ) -> Result<Option<crate::domain::photo_place::PhotoCoordinates>, ScanError>;
    fn retry_skipped(&mut self, kind: PhotoIndexKind) -> Result<(), ScanError>;
    fn discard_retired(&mut self, kind: PhotoIndexKind) -> Result<usize, ScanError>;
}

pub(crate) trait PhotoIndexResources {
    type Analyzer: PhotoAnalyzer;
    fn bundled(&self, data: &std::path::Path) -> Result<bool, ScanError>;
    fn needs_download(
        &self,
        kind: PhotoIndexKind,
        models: &std::path::Path,
    ) -> Result<bool, ScanError>;
    fn area(&self, id: u32) -> Result<crate::domain::photo_place::PhotoPlace, ScanError>;
    fn analyzer(
        &self,
        policy: IndexPolicy,
        models: std::path::PathBuf,
        data: std::path::PathBuf,
    ) -> Self::Analyzer;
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
    fn read_text(
        &mut self,
        input: impl std::io::Read + std::io::Seek,
        cancel: &AtomicBool,
    ) -> Result<PhotoText, ScanError>;

    fn analyze(
        &mut self,
        candidate: &FingerprintCandidate,
        cancel: &AtomicBool,
    ) -> Result<PhotoObservation, ScanError>;
}
