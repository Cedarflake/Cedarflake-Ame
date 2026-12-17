use std::fs::File;
use std::io::{Read, Write};
use std::path::Path;
use std::sync::atomic::AtomicBool;

use ort::session::{Session, builder::GraphOptimizationLevel};

use super::super::dll_search::RuntimeDllDirectory;
use super::super::protocol::{self, Request, Response};
use super::super::{RuntimeError, artifacts, binaries, worker::fail};
use super::{ModelSource, faces::FaceReader, ocr::TextReader};
use crate::domain::photo_index::{PhotoIndexKind, PhotoObservation};

enum Reader {
    Text(TextReader),
    People(FaceReader),
}

struct Model {
    reader: Reader,
    _artifacts: Vec<File>,
    _dll_directory: RuntimeDllDirectory,
}
impl Model {
    fn load(kind: PhotoIndexKind, models: &Path, runtime: &Path) -> Result<Self, RuntimeError> {
        if std::env::var("ORT_DISABLE_TELEMETRY").as_deref() != Ok("1") {
            return Err(RuntimeError::Configuration);
        }
        let source = ModelSource::for_kind(kind, false).ok_or(RuntimeError::Configuration)?;
        let native = binaries::native();
        let mut guards = artifacts::pin_directory(runtime)?;
        guards.extend(artifacts::pin_directory(models)?);
        for (directory, files) in [
            (runtime, &[&native.cpu, &native.cpu_provider][..]),
            (models, source.files()),
        ] {
            for file in files {
                guards.push(artifacts::verify_file_cancellable(
                    &directory.join(file.name),
                    file,
                    &AtomicBool::new(false),
                )?);
            }
        }
        let dll_directory = RuntimeDllDirectory::install(runtime)?;
        let env = ort::init_from(runtime.join(native.cpu.name))
            .map_err(|_| RuntimeError::RuntimeUnavailable)?
            .with_name("ame-photo-index")
            .with_telemetry(false)
            .build()
            .map_err(|_| RuntimeError::RuntimeUnavailable)?;
        let session = |name: &str| -> ort::Result<Session> {
            Session::builder(&env)?
                .with_intra_threads(1)?
                .with_inter_threads(1)?
                .with_parallel_execution(false)?
                .with_memory_pattern(false)?
                .with_config_entry("session.intra_op.allow_spinning", "0")?
                .with_config_entry("session.inter_op.allow_spinning", "0")?
                .with_optimization_level(GraphOptimizationLevel::Level1)?
                .commit_from_file(models.join(name))
        };
        let open = |name| session(name).map_err(|_| RuntimeError::RuntimeUnavailable);
        let reader = match source.kind {
            super::source::Family::Text => Reader::Text(TextReader::new(
                open(super::source::DETECTOR.name)?,
                open(super::source::READER.name)?,
            )?),
            super::source::Family::People => Reader::People(FaceReader::new(
                open(super::source::YUNET.name)?,
                open(super::source::SFACE.name)?,
            )),
        };
        Ok(Self {
            reader,
            _artifacts: guards,
            _dll_directory: dll_directory,
        })
    }

    fn infer(&mut self, image: &image::RgbImage) -> Result<Vec<u8>, RuntimeError> {
        let observation = match &mut self.reader {
            Reader::Text(reader) => PhotoObservation::Text(reader.read(image)?),
            Reader::People(reader) => PhotoObservation::People(reader.read(image)?),
        };
        if !observation.valid() {
            return Err(RuntimeError::Inference);
        }
        let encoded = serde_json::to_vec(&observation).map_err(|_| RuntimeError::Protocol)?;
        if encoded.len() <= protocol::MAX_PHOTO_BYTES {
            return Ok(encoded);
        }
        // Keep dense pages searchable within the existing IPC and catalog limits.
        let PhotoObservation::Text(mut lines) = observation else {
            return Err(RuntimeError::Protocol);
        };
        for line in &mut lines {
            line.cuts.clear();
        }
        serde_json::to_vec(&PhotoObservation::Text(lines)).map_err(|_| RuntimeError::Protocol)
    }
}

pub(in crate::adapters::classification_runtime) fn serve(
    input: &mut impl Read,
    output: &mut impl Write,
    session: u64,
    kind: PhotoIndexKind,
    models: &Path,
    runtime: &Path,
) -> Result<(), RuntimeError> {
    let mut engine = match Model::load(kind, models, runtime) {
        Ok(engine) => engine,
        Err(error) => {
            fail(output, session, None, &error)?;
            return Err(error);
        }
    };
    let contract = *blake3::hash(kind.pipeline().as_bytes()).as_bytes();
    protocol::write(
        output,
        &Response::Ready {
            version: protocol::VERSION,
            session,
            contract,
        },
        &[],
    )?;
    let mut previous = 0;
    while let Some(frame) = protocol::read(input)? {
        let Request::ReadPhoto {
            session: incoming,
            request,
            width,
            height,
        } = frame.message
        else {
            return Err(RuntimeError::Protocol);
        };
        if incoming != session || request <= previous {
            return Err(RuntimeError::Protocol);
        }
        previous = request;
        let rgb = image::RgbImage::from_raw(width, height, frame.payload)
            .ok_or(RuntimeError::InvalidInput)?;
        let bytes = match engine.infer(&rgb) {
            Ok(bytes) => bytes,
            Err(error) => {
                fail(output, session, Some(request), &error)?;
                return Err(error);
            }
        };
        let length = u32::try_from(bytes.len()).map_err(|_| RuntimeError::Protocol)?;
        protocol::write(
            output,
            &Response::Photo {
                session,
                request,
                length,
            },
            &bytes,
        )?;
    }
    Ok(())
}
