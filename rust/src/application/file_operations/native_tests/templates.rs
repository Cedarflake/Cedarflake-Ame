use super::*;
use crate::domain::file_operation_exports::FileOrganizationRule;
use crate::domain::file_operation_selection::{FileOperationCommand, FileOperationSelectionScope};

#[test]
#[ignore = "requires guest-local Windows Sandbox fixtures"]
fn file_operation_sandbox_template_examples_bound_the_copy_and_rename() {
    assert!(
        std::env::var("USERNAME").is_ok_and(|name| name.eq_ignore_ascii_case("WDAGUtilityAccount"))
    );
    let fixture = tempfile::tempdir().unwrap();
    let source = fixture.path().join("source");
    let export = fixture.path().join("dest");
    fs::create_dir(&source).unwrap();
    fs::create_dir(&export).unwrap();
    let sentinel = fixture.path().join("sibling");
    fs::write(&sentinel, b"untouched").unwrap();
    let mut expected = std::collections::BTreeMap::new();
    for (i, name) in ["a.png", "风景.2.png", "c.PNG", "d.png"]
        .into_iter()
        .enumerate()
    {
        let path = source.join(name);
        RgbImage::from_pixel(16, 12, Rgb([23, 86, i as u8]))
            .save(&path)
            .unwrap();
        expected.insert(name, fs::read(&path).unwrap());
    }
    let storage = StoragePaths {
        catalog_path: fixture.path().join("catalog.sqlite3"),
        preview_root: fixture.path().join("previews"),
        preview_budget_bytes: 1024 * 1024,
        settings_path: fixture.path().join("settings.sqlite3"),
    };
    scan_library::run_scan_with_storage(
        ScanRequest {
            scan_id: "template-photos".into(),
            root_path: source.to_string_lossy().into_owned(),
            max_items: None,
            max_entries: None,
            preview_edge: 128,
        },
        |_| true,
        storage.clone(),
    )
    .unwrap();
    let journal = SqliteFileOperationJournal::open(storage.catalog_path.clone()).unwrap();
    let root = journal.publication_roots().unwrap().remove(0);
    let catalog = SqliteCatalog::open(storage.catalog_path.clone()).unwrap();
    let locations = expected
        .keys()
        .map(|name| {
            selection(
                &catalog
                    .load_incremental_location_by_relative_path(&root.root_id, name)
                    .unwrap()
                    .unwrap(),
            )
        })
        .collect::<Vec<_>>();
    let draft = || {
        let draft = FileOperationSelectionSession::for_catalog(
            storage.catalog_path.clone(),
            FileOperationSelectionScope::Locations,
        )
        .unwrap();
        draft.append_locations(locations.clone()).unwrap();
        assert_eq!(draft.prepare().unwrap().file_count, 4);
        draft
    };
    let copy = draft();
    assert!(
        copy.naming_examples("../escape".into(), false, 0, 3)
            .is_err()
    );
    let pattern = "旅/[YYYY]/[MM]/[DD]";
    let previews = copy.naming_examples(pattern.into(), false, 0, 3).unwrap();
    assert_eq!(previews.len(), 3);
    let tail = copy.naming_examples(pattern.into(), false, 3, 3).unwrap();
    assert_eq!(tail.len(), 1);
    assert!(copy.naming_examples("[album]".into(), false, 3, 3).is_err());
    assert_eq!(fs::read_dir(&export).unwrap().count(), 0);
    let command = |template: &str| FileOperationCommand {
        metadata_edit: None,
        action: FileAction::Copy,
        organization_rule: FileOrganizationRule::Template,
        destination_directory: Some(export.to_string_lossy().into_owned()),
        template: Some(template.into()),
        new_name: None,
    };
    assert!(matches!(
        copy.execute("unreviewed".into(), command("wrong"), Default::default(), None),
        Err(error) if error.code == "file_template_changed"
    ));
    let completed = exports::finish(
        copy.execute(
            "template-copy".into(),
            command(pattern),
            Default::default(),
            None,
        )
        .unwrap(),
    );
    assert_eq!(completed.published_items, 4, "{:?}", completed.failure);
    copy.close().unwrap();
    let output = export.join(&previews[0].destination);
    for (name, bytes) in &expected {
        assert_eq!(
            fs::read(output.parent().unwrap().join(name)).unwrap(),
            *bytes
        );
        assert_eq!(fs::read(source.join(name)).unwrap(), *bytes);
    }
    let rename = draft();
    let template = "照片-[abc]-[NNN]-[name]";
    let mut reviewed = rename.naming_examples(template.into(), true, 0, 3).unwrap();
    reviewed.extend(rename.naming_examples(template.into(), true, 3, 3).unwrap());
    assert_eq!(reviewed.len(), 4);
    assert!(reviewed[3].destination.starts_with("照片-d-004-"));
    for (sample, prefix) in reviewed
        .iter()
        .zip(["照片-a-001-", "照片-b-002-", "照片-c-003-"])
    {
        assert!(sample.destination.starts_with(prefix));
    }
    let conflict = source.join(&reviewed[0].destination);
    fs::write(&conflict, b"existing").unwrap();
    let command = FileOperationCommand {
        metadata_edit: None,
        action: FileAction::Rename,
        destination_directory: None,
        organization_rule: FileOrganizationRule::Template,
        template: Some(template.into()),
        new_name: None,
    };
    let completed = exports::finish(
        rename
            .execute("template-rename".into(), command, Default::default(), None)
            .unwrap(),
    );
    assert_eq!(completed.published_items, 4, "{:?}", completed.failure);
    rename.close().unwrap();
    assert_eq!(fs::read(&conflict).unwrap(), b"existing");
    for preview in &reviewed[1..] {
        assert_eq!(
            fs::read(source.join(&preview.destination)).unwrap(),
            expected[preview.original.as_str()]
        );
    }
    let digest = |bytes: &[u8]| (bytes.len(), Sha256::digest(bytes));
    let mut actual = fs::read_dir(&source)
        .unwrap()
        .map(|item| item.unwrap().path())
        .filter(|path| *path != conflict)
        .map(|path| digest(&fs::read(path).unwrap()))
        .collect::<Vec<_>>();
    let mut before = expected
        .values()
        .map(|bytes| digest(bytes))
        .collect::<Vec<_>>();
    before.sort();
    actual.sort();
    assert_eq!(actual, before);
    assert!(expected.keys().all(|name| !source.join(name).exists()));
    assert_eq!(fs::read(sentinel).unwrap(), b"untouched");
}
