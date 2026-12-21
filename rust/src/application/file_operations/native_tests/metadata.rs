use super::*;
use crate::domain::file_operation_exports::FileOrganizationRule;
use crate::domain::file_operation_selection::{FileOperationCommand, FileOperationSelectionScope};
use crate::domain::media_metadata::PhotoMetadataEdit;

#[test]
#[ignore = "requires guest-local Windows Sandbox fixtures"]
fn file_operation_sandbox_metadata_exports_keep_originals_and_publish_new_evidence() {
    check_metadata(false);
}

#[test]
#[ignore = "requires guest-local Windows Sandbox fixtures on a transaction-capable NTFS volume"]
fn file_operation_sandbox_metadata_updates_only_the_selected_original() {
    check_metadata(true);
}

fn check_metadata(update_original: bool) {
    assert!(
        std::env::var("USERNAME").is_ok_and(|name| name.eq_ignore_ascii_case("WDAGUtilityAccount"))
    );
    let fixture = tempfile::tempdir().unwrap();
    let root = fixture.path().join("图库");
    let destination = root.join("edited");
    fs::create_dir_all(&destination).unwrap();
    let original_path = root.join("风景.png");
    RgbImage::from_pixel(16, 12, Rgb([23, 86, 137]))
        .save(&original_path)
        .unwrap();
    let original = fs::read(&original_path).unwrap();
    let storage = StoragePaths {
        catalog_path: fixture.path().join("catalog.sqlite3"),
        preview_root: fixture.path().join("previews"),
        preview_budget_bytes: 1024 * 1024,
        settings_path: fixture.path().join("settings.sqlite3"),
    };
    scan_library::run_scan_with_storage(
        ScanRequest {
            scan_id: "copy-edit".into(),
            root_path: root.to_string_lossy().into_owned(),
            max_items: None,
            max_entries: None,
            preview_edge: 128,
        },
        |_| true,
        storage.clone(),
    )
    .unwrap();
    let journal = SqliteFileOperationJournal::open(storage.catalog_path.clone()).unwrap();
    let id = journal.publication_roots().unwrap().remove(0).root_id;
    let catalog = SqliteCatalog::open(storage.catalog_path.clone()).unwrap();
    let lookup = |name: &str| {
        catalog
            .load_incremental_location_by_relative_path(&id, name)
            .unwrap()
            .unwrap()
    };
    let source = lookup("风景.png");
    let editor =
        |batch: &str, asset: &AssetLocationView, action: FileAction, edit: PhotoMetadataEdit| {
            let session = FileOperationSelectionSession::for_catalog(
                storage.catalog_path.clone(),
                FileOperationSelectionScope::Locations,
            )
            .unwrap();
            session.append_locations(vec![selection(asset)]).unwrap();
            assert_eq!(session.prepare().unwrap().file_count, 1);
            let progress = exports::finish(
                session
                    .execute(
                        batch.into(),
                        FileOperationCommand {
                            action,
                            destination_directory: (action == FileAction::Copy)
                                .then(|| destination.to_string_lossy().into_owned()),
                            organization_rule: FileOrganizationRule::Direct,
                            new_name: None,
                            template: None,
                            metadata_edit: Some(edit.clone()),
                        },
                        Default::default(),
                        None,
                    )
                    .unwrap(),
            );
            session.close().unwrap();
            assert!(progress.export.is_none());
            let saved = journal.batch_page(batch, None, 1).unwrap().remove(0);
            assert_eq!(saved.authorization.request.metadata_edit, Some(edit));
            assert_eq!(
                progress.published_items, 1,
                "{progress:?}: {:?}",
                saved.checkpoint.issue
            );
        };
    let changes = PhotoMetadataEdit {
        strip_private: false,
        capture_time: Some("2024-02-29T21:59:59".into()),
        shift_minutes: None,
        camera_make: Some("Ame Camera".into()),
        camera_model: None,
        artist: Some("Artist".into()),
    };
    let native = WindowsFileOperations::new(None);
    let mut request = authorization(
        &native,
        &journal.publication_roots().unwrap().remove(0),
        &source,
        "cancel",
        FileAction::Copy,
        &destination,
        "unused.png",
    )
    .request;
    request.metadata_edit = Some(changes.clone());
    let stop = FileOperationControl::default();
    stop.cancel();
    assert_eq!(
        native.execute(&request, &stop).unwrap_err().kind,
        Kind::Cancelled
    );
    assert_eq!(fs::read_dir(&destination).unwrap().count(), 0);
    let conflict = destination.join("风景.png");
    fs::write(&conflict, b"do not overwrite").unwrap();
    editor("copy-date", &source, FileAction::Copy, changes.clone());
    let edited = lookup("edited/风景(1).png");
    assert_ne!(edited.asset_id, source.asset_id);
    assert_eq!(edited.camera.make.as_deref(), Some("Ame Camera"));
    assert_eq!(
        edited.capture_time.as_ref().unwrap().local_time,
        "2024-02-29T21:59:59.000000000"
    );
    let bytes = fs::read(&edited.absolute_path).unwrap();
    assert_ne!(original, bytes);
    let strip = PhotoMetadataEdit {
        strip_private: true,
        capture_time: None,
        shift_minutes: None,
        camera_make: None,
        camera_model: None,
        artist: None,
    };
    editor("copy-strip", &edited, FileAction::Copy, strip.clone());
    let clean = journal
        .batch_page("copy-strip", None, 1)
        .unwrap()
        .remove(0)
        .checkpoint
        .receipt
        .unwrap()
        .destination
        .unwrap();
    assert_ne!(clean.state.file_identity, edited.file_identity);
    let clean_name = std::path::Path::new(&clean.state.absolute_path)
        .file_name()
        .unwrap()
        .to_str()
        .unwrap();
    let stored = lookup(&format!("edited/{clean_name}"));
    assert!(stored.capture_time.is_none() && stored.camera.make.is_none());
    assert_eq!(fs::read(stored.absolute_path).unwrap(), original);
    assert_eq!(fs::read(&edited.absolute_path).unwrap(), bytes);
    assert_eq!(fs::read(&conflict).unwrap(), b"do not overwrite");
    assert_eq!(fs::read(&original_path).unwrap(), original);
    assert_eq!(fs::read_dir(&destination).unwrap().count(), 3);

    if !update_original {
        return;
    }
    request.action = FileAction::UpdateMetadata;
    request.destination = None;
    assert_eq!(
        native.execute(&request, &stop).unwrap_err().kind,
        Kind::Cancelled
    );
    let reader = fs::File::open(&original_path).unwrap();
    assert_eq!(
        native
            .execute(&request, &Default::default())
            .unwrap_err()
            .kind,
        Kind::OriginalUpdateUnavailable
    );
    drop(reader);
    assert_eq!(fs::read(&original_path).unwrap(), original);

    editor(
        "original-date",
        &source,
        FileAction::UpdateMetadata,
        changes,
    );
    let changed = lookup("风景.png");
    assert_eq!(changed.asset_id, source.asset_id);
    assert_eq!(changed.file_identity, source.file_identity);
    assert_ne!(changed.source_generation, source.source_generation);
    assert_eq!(changed.camera.make.as_deref(), Some("Ame Camera"));
    assert_eq!(fs::read(&original_path).unwrap(), bytes);

    assert_eq!(
        native
            .execute(&request, &Default::default())
            .unwrap_err()
            .kind,
        Kind::SourceChanged
    );
    let mut interrupted = journal
        .batch_page("original-date", None, 1)
        .unwrap()
        .remove(0);
    interrupted.checkpoint.phase = Phase::NativeCompleted;
    assert!(matches!(
        inspect_file_operation(&interrupted, &native),
        FileOperationInspection::Completed(_)
    ));
    interrupted.checkpoint.phase = Phase::Executing;
    interrupted.checkpoint.receipt = None;
    assert!(matches!(
        inspect_file_operation(&interrupted, &native),
        FileOperationInspection::NeedsAttention(_)
    ));

    editor(
        "original-strip",
        &changed,
        FileAction::UpdateMetadata,
        strip.clone(),
    );
    let stripped = lookup("风景.png");
    assert!(stripped.capture_time.is_none() && stripped.camera.make.is_none());
    assert_eq!(fs::read(&original_path).unwrap(), original);
    assert_eq!(fs::read(&conflict).unwrap(), b"do not overwrite");
    assert_eq!(fs::read_dir(&root).unwrap().count(), 2);
    assert_eq!(fs::read_dir(&destination).unwrap().count(), 3);

    editor("strip-again", &stripped, FileAction::UpdateMetadata, strip);
    let unchanged = lookup("风景.png");
    assert_eq!(unchanged.source_revision, stripped.source_revision);
    assert_eq!(unchanged.source_generation, stripped.source_generation);
    assert_eq!(unchanged.modified_unix_ms, stripped.modified_unix_ms);
    assert_eq!(
        native
            .inspect_source(original_path.to_str().unwrap())
            .unwrap()
            .state
            .source_revision,
        stripped.source_revision
    );

    let alias = root.join("alias.png");
    fs::hard_link(&original_path, &alias).unwrap();
    request.source = native
        .inspect_source(original_path.to_str().unwrap())
        .unwrap();
    assert_eq!(
        native
            .execute(&request, &Default::default())
            .unwrap_err()
            .kind,
        Kind::OriginalUpdateUnavailable
    );
    assert_eq!(fs::read(&original_path).unwrap(), original);
    assert_eq!(fs::read(alias).unwrap(), original);
    assert_eq!(fs::read_dir(&root).unwrap().count(), 3);
}
