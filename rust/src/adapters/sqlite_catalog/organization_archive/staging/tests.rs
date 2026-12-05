use std::cell::{Cell, RefCell};
use std::collections::VecDeque;
use std::fs;

use serde_json::{Value, json};

use crate::domain::ScanError;
use crate::ports::catalog_capacity::CatalogCapacity;
use crate::ports::organization_archive::OrganizationArchiveRepository;

use super::super::tests::{assert_no_scratch, fixture};
use super::*;

struct SimulatedCapacity {
    available: RefCell<VecDeque<u64>>,
    fallback: Cell<u64>,
}

impl SimulatedCapacity {
    fn new(values: impl IntoIterator<Item = u64>, fallback: u64) -> Self {
        Self {
            available: RefCell::new(values.into_iter().collect()),
            fallback: Cell::new(fallback),
        }
    }

    fn replace(&self, values: impl IntoIterator<Item = u64>, fallback: u64) {
        *self.available.borrow_mut() = values.into_iter().collect();
        self.fallback.set(fallback);
    }
}

impl CatalogCapacity for SimulatedCapacity {
    fn available_for(&self, _: &Path) -> Result<u64, ScanError> {
        Ok(self
            .available
            .borrow_mut()
            .pop_front()
            .unwrap_or_else(|| self.fallback.get()))
    }
}

#[test]
fn organization_archive_inspection_distinguishes_storage_failure_from_invalid_records() {
    let storage = write_error(
        "album",
        rusqlite::Error::SqliteFailure(rusqlite::ffi::Error::new(rusqlite::ffi::SQLITE_FULL), None),
    );
    assert_eq!(storage.code, "organization_archive_space_insufficient");
    let invalid = write_error(
        "album",
        rusqlite::Error::SqliteFailure(
            rusqlite::ffi::Error::new(rusqlite::ffi::SQLITE_CONSTRAINT_PRIMARYKEY),
            None,
        ),
    );
    assert_eq!(invalid.code, "organization_archive_records_invalid");
}

#[test]
fn organization_archive_staging_accepts_a_small_archive_on_a_small_volume() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("small.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let capacity = Rc::new(SimulatedCapacity::new([], 8 * 1024 * 1024));
    let staged = read_with_capacity(&archive, directory.path(), capacity, &mut |_| true).unwrap();
    assert!(staged.verified.record_count > 0);
    drop(staged);
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_staging_stops_when_space_falls_and_succeeds_after_space_is_freed() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("capacity-change.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let before = fs::read(&archive).unwrap();
    let changes = catalog.connection.total_changes();
    let capacity = Rc::new(SimulatedCapacity::new([64 * 1024 * 1024, 0], 0));
    let failure = read_with_capacity(&archive, directory.path(), capacity.clone(), &mut |_| true)
        .err()
        .unwrap();
    assert_eq!(failure.code, "organization_archive_space_insufficient");
    assert_eq!(catalog.connection.total_changes(), changes);
    assert_eq!(fs::read(&archive).unwrap(), before);
    assert_no_scratch(directory.path());

    capacity.replace([], 8 * 1024 * 1024);
    let staged = read_with_capacity(&archive, directory.path(), capacity, &mut |_| true).unwrap();
    assert!(staged.verified.record_count > 0);
    drop(staged);
    assert_no_scratch(directory.path());
}

fn entries(path: &Path) -> Vec<Value> {
    fs::read_to_string(path)
        .unwrap()
        .lines()
        .map(|line| serde_json::from_str(line).unwrap())
        .collect()
}

fn write_archive(path: &Path, entries: &[Value]) {
    let mut bytes = Vec::new();
    let version = entries[0]["header"]["version"].as_u64().unwrap() as u32;
    let mut counts = vec![0_u64; records::kind_count(version)];
    for entry in entries.iter().filter(|entry| entry["type"] != "footer") {
        if version < 5
            && entry["kind"]
                .as_str()
                .is_some_and(|kind| kind.starts_with("classification_"))
        {
            continue;
        }
        serde_json::to_writer(&mut bytes, entry).unwrap();
        bytes.push(b'\n');
        if entry["type"] == "row" {
            let kind = records::KINDS
                .iter()
                .position(|kind| kind.name == entry["kind"])
                .unwrap();
            counts[kind] += 1;
        }
    }
    let checksum = blake3::hash(&bytes).to_hex().to_string();
    serde_json::to_writer(
        &mut bytes,
        &json!({"type":"footer", "counts":counts, "checksum":checksum}),
    )
    .unwrap();
    bytes.push(b'\n');
    fs::write(path, bytes).unwrap();
}

fn set_version(entries: &mut [Value], version: u32) {
    entries[0]["header"]["version"] = json!(version);
    if version < 9 {
        for entry in entries
            .iter_mut()
            .filter(|entry| entry["kind"] == "review_scope")
        {
            entry["values"].as_array_mut().unwrap().truncate(10);
        }
    }
}

#[test]
fn organization_archive_inspection_accepts_version_five_without_managed_origins() {
    use crate::domain::classification::{
        CategoryDefinition, CategoryId, ClassificationRecordId, Taxonomy,
    };
    use crate::ports::classification::ClassificationRepository;

    let (directory, mut catalog) = fixture();
    let rules = Taxonomy::new(vec![
        CategoryDefinition::new(
            CategoryId::new("drawing".into()).unwrap(),
            "Drawing".into(),
            vec!["an illustration".into()],
        )
        .unwrap(),
    ])
    .unwrap();
    let before = catalog.load_classification_state().unwrap();
    catalog
        .configure_classification(
            &ClassificationRecordId::new("configure".into()).unwrap(),
            before.revision,
            &rules,
        )
        .unwrap();
    let archive = directory.path().join("version-five.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let mut rows = entries(&archive);
    set_version(&mut rows, 5);
    rows[0]["header"]["source_schema"] = json!(70);
    rows.iter_mut()
        .find(|row| row["kind"] == "review_scope")
        .unwrap()["values"][9] = json!(super::super::super::metadata_filter_payload::LEGACY_EMPTY);
    write_archive(&archive, &rows);
    let before = fs::read(&archive).unwrap();
    let staged = read(&archive, directory.path(), &mut |_| true).unwrap();
    let label: String = staged
        .connection
        .query_row(
            "SELECT label FROM archive_classification_category WHERE category_id = 'drawing'",
            [],
            |row| row.get(0),
        )
        .unwrap();
    assert_eq!(label, "Drawing");
    let origins: i64 = staged
        .connection
        .query_row(
            "SELECT COUNT(*) FROM archive_classification_origin",
            [],
            |row| row.get(0),
        )
        .unwrap();
    assert_eq!(origins, 0);
    assert_eq!(fs::read(&archive).unwrap(), before);
    drop(staged);
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_inspection_upgrades_v1_native_copy_evidence_without_changing_input() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("version-one.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let mut rows = entries(&archive);
    set_version(&mut rows, 1);
    for row in &mut rows {
        match row["kind"].as_str() {
            Some("review_scope") => row["values"].as_array_mut().unwrap().truncate(7),
            Some("bookmark") => row["values"].as_array_mut().unwrap().truncate(6),
            _ => {}
        }
    }
    let index = rows
        .iter()
        .position(|row| row["kind"] == "version_evidence")
        .unwrap();
    let values = rows[index]["values"].as_array_mut().unwrap();
    values.truncate(10);
    values[5] = json!("windows-file-id-128-v1");
    values[6] = json!("0000000000000001:00000000000000000000000000000001");
    let mut alias = rows[index].clone();
    alias["values"][0] = json!("old-hardlink");
    rows.insert(index + 1, alias);
    write_archive(&archive, &rows);
    let original = fs::read(&archive).unwrap();
    let staged = read(&archive, directory.path(), &mut |_| true).unwrap();
    assert_eq!(
        staged
            .connection
            .query_row(
                "SELECT COUNT(*) FROM archive_version_evidence WHERE native_copy_count = 2",
                [],
                |row| row.get::<_, i64>(0),
            )
            .unwrap(),
        2
    );
    assert_eq!(fs::read(&archive).unwrap(), original);
    drop(staged);
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_inspection_rejects_unproven_native_copy_counts() {
    let (directory, catalog) = fixture();
    let archive = directory
        .path()
        .join("invalid-native-copy-counts.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let original = entries(&archive);
    assert_eq!(original[0]["header"]["version"], codec::VERSION);
    for copies in [json!(0), json!(-1), Value::Null] {
        let mut rows = original.clone();
        rows.iter_mut()
            .find(|row| row["kind"] == "version_evidence")
            .unwrap()["values"][10] = copies;
        write_archive(&archive, &rows);
        assert_eq!(
            read(&archive, directory.path(), &mut |_| true)
                .err()
                .unwrap()
                .code,
            "organization_archive_invalid"
        );
        assert_no_scratch(directory.path());
    }
}

#[test]
fn organization_archive_inspection_upgrades_v2_ordering_without_rewriting_input() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("version-two.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let mut rows = entries(&archive);
    set_version(&mut rows, 2);
    for row in &mut rows {
        match row["kind"].as_str() {
            Some("review_scope") => row["values"].as_array_mut().unwrap().truncate(7),
            Some("bookmark") => row["values"].as_array_mut().unwrap().truncate(6),
            _ => {}
        }
    }
    write_archive(&archive, &rows);
    let before = fs::read(&archive).unwrap();
    let staged = read(&archive, directory.path(), &mut |_| true).unwrap();
    let restored: (String, String, bool) = staged.connection.query_row(
        "SELECT sort_key, sort_direction, primary_number = admission_id FROM archive_review_scope, archive_bookmark",
        [], |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
    ).unwrap();
    assert_eq!(
        restored,
        ("library_admission".into(), "descending".into(), true)
    );
    assert_eq!(fs::read(&archive).unwrap(), before);
}

#[test]
fn organization_archive_inspection_upgrades_legacy_filters_and_rejects_invalid_payloads() {
    use crate::domain::gallery_metadata_filter::GalleryMetadataFilter;
    let (directory, catalog) = fixture();
    let archive = directory.path().join("metadata.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let original = entries(&archive);
    let mut old = original.clone();
    set_version(&mut old, 7);
    write_archive(&archive, &old);
    let version_seven = read(&archive, directory.path(), &mut |_| true).unwrap();
    assert_eq!(
        version_seven
            .connection
            .query_row(
                "SELECT name FROM archive_album WHERE album_id = 'album-a'",
                [],
                |row| row.get::<_, String>(0)
            )
            .unwrap(),
        "风景🌲"
    );
    assert_eq!(
        version_seven
            .connection
            .query_row("SELECT COUNT(*) FROM archive_album_icon", [], |row| row
                .get::<_, i64>(0))
            .unwrap(),
        0
    );
    drop(version_seven);
    set_version(&mut old, 3);
    old.iter_mut()
        .find(|row| row["kind"] == "review_scope")
        .unwrap()["values"]
        .as_array_mut()
        .unwrap()
        .truncate(9);
    write_archive(&archive, &old);
    let before = fs::read(&archive).unwrap();
    let staged = read(&archive, directory.path(), &mut |_| true).unwrap();
    let payload: String = staged
        .connection
        .query_row(
            "SELECT metadata_filter FROM archive_review_scope",
            [],
            |row| row.get(0),
        )
        .unwrap();
    assert_eq!(
        serde_json::from_str::<GalleryMetadataFilter>(&payload).unwrap(),
        GalleryMetadataFilter::default()
    );
    assert_eq!(fs::read(&archive).unwrap(), before);
    drop(staged);
    let retained = GalleryMetadataFilter {
        extensions: vec!["png".into()],
        camera_text: "Saved camera".into(),
        ..Default::default()
    };
    let mut version_six = original.clone();
    set_version(&mut version_six, 6);
    version_six
        .iter_mut()
        .find(|row| row["kind"] == "review_scope")
        .unwrap()["values"][9] = json!(
        super::super::super::metadata_filter_payload::encode_legacy(&retained)
    );
    write_archive(&archive, &version_six);
    let before = fs::read(&archive).unwrap();
    let staged = read(&archive, directory.path(), &mut |_| true).unwrap();
    let payload: String = staged
        .connection
        .query_row(
            "SELECT metadata_filter FROM archive_review_scope",
            [],
            |row| row.get(0),
        )
        .unwrap();
    assert_eq!(
        serde_json::from_str::<GalleryMetadataFilter>(&payload).unwrap(),
        retained
    );
    assert_eq!(fs::read(&archive).unwrap(), before);
    drop(staged);
    for payload in ["{}".to_owned(), "x".repeat(4097)] {
        for version in [6, codec::VERSION] {
            let mut invalid = original.clone();
            set_version(&mut invalid, version);
            invalid
                .iter_mut()
                .find(|row| row["kind"] == "review_scope")
                .unwrap()["values"][9] = json!(payload);
            write_archive(&archive, &invalid);
            assert_eq!(
                read(&archive, directory.path(), &mut |_| true)
                    .err()
                    .unwrap()
                    .code,
                "organization_archive_records_invalid"
            );
        }
    }
}

#[test]
fn organization_archive_inspection_rejects_identifiers_that_cannot_be_used_by_commands() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("identifiers.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let original = entries(&archive);
    for identifier in [String::new(), "a".repeat(257), "album\nidentifier".into()] {
        let mut rows = original.clone();
        rows.iter_mut().find(|row| row["kind"] == "album").unwrap()["values"][0] =
            json!(identifier);
        write_archive(&archive, &rows);
        assert_eq!(
            read(&archive, directory.path(), &mut |_| true)
                .err()
                .unwrap()
                .code,
            "organization_archive_records_invalid"
        );
        assert_no_scratch(directory.path());
    }
}

#[test]
fn organization_archive_inspection_validates_and_counts_logical_groups_without_live_writes() {
    let (directory, catalog) = fixture();
    catalog
        .connection
        .execute_batch(
            "INSERT INTO organization_records
        VALUES ('alias', NULL, 'pending', 0, 0, 0, 1, 1, NULL);
        INSERT INTO organization_record_groups VALUES ('alias', 'record-a');",
        )
        .unwrap();
    let archive = directory.path().join("恢复.ame-backup");
    let exported = catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let changes = catalog.connection.total_changes();
    let before = fs::read(&archive).unwrap();
    let inspection = catalog
        .inspect_organization_archive(&archive, &mut |_| true)
        .unwrap();
    assert_eq!(inspection.archive_id, exported.archive_id);
    assert_eq!(inspection.record_count, exported.record_count);
    assert_eq!(inspection.checksum.len(), 64);
    assert_eq!(inspection.active_albums, 1);
    assert_eq!(inspection.groups, 1);
    assert_eq!(inspection.favorite_groups, 1);
    assert_eq!(inspection.conflicting_groups, 1);
    assert_eq!(inspection.duplicate_choices, 1);
    assert!(inspection.has_continuation);
    assert_eq!(catalog.connection.total_changes(), changes);
    assert_eq!(fs::read(archive).unwrap(), before);
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_inspection_rejects_valid_checksums_with_broken_relationships() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("input.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let original = entries(&archive);
    for scenario in [
        "missing_album",
        "missing_group",
        "missing_target",
        "future_revision",
        "bookmark_scope",
        "retired_assignment",
        "duplicate_album",
        "non_deferred_conflict",
        "invalid_favorite",
        "unowned_admission",
        "history_revision",
    ] {
        let mut altered = original.clone();
        match scenario {
            "missing_album" => altered
                .retain(|entry| !(entry["kind"] == "album" && entry["values"][0] == "album-a")),
            "missing_group" => altered.retain(|entry| entry["kind"] != "group"),
            "missing_target" => altered.retain(|entry| entry["kind"] != "operation_target"),
            "unowned_admission" => altered.retain(|entry| entry["kind"] != "admission_source"),
            "history_revision" => {
                altered
                    .iter_mut()
                    .find(|entry| entry["kind"] == "operation_change")
                    .unwrap()["values"][6] = json!(2)
            }
            "future_revision" => {
                altered
                    .iter_mut()
                    .find(|entry| entry["kind"] == "record")
                    .unwrap()["values"][4] = json!(4)
            }
            "bookmark_scope" => altered.retain(|entry| entry["kind"] != "review_scope"),
            "retired_assignment" => {
                let record = altered
                    .iter_mut()
                    .find(|entry| entry["kind"] == "record")
                    .unwrap();
                record["values"][1] = json!("album-b");
                record["values"][2] = json!("organized");
            }
            "duplicate_album" => {
                let index = altered
                    .iter()
                    .position(|entry| entry["kind"] == "album")
                    .unwrap();
                altered.insert(index, altered[index].clone());
            }
            "non_deferred_conflict" => {
                altered
                    .iter_mut()
                    .find(|entry| entry["kind"] == "record")
                    .unwrap()["values"][2] = json!("ignored")
            }
            "invalid_favorite" => {
                altered
                    .iter_mut()
                    .find(|entry| entry["kind"] == "record")
                    .unwrap()["values"][3] = json!(2)
            }
            _ => unreachable!(),
        }
        write_archive(&archive, &altered);
        let failure = catalog
            .inspect_organization_archive(&archive, &mut |_| true)
            .unwrap_err();
        assert_eq!(
            failure.code, "organization_archive_records_invalid",
            "{scenario}"
        );
        assert_no_scratch(directory.path());
        assert_eq!(
            catalog
                .connection
                .query_row("SELECT revision FROM organization_state", [], |row| row
                    .get::<_, i64>(0))
                .unwrap(),
            3
        );
    }
}

#[test]
fn organization_archive_inspection_rejects_group_cycles_but_preserves_deleted_undo_targets() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("groups.ame-backup");
    catalog.connection.execute_batch("INSERT INTO organization_records
        VALUES ('record-b', NULL, 'pending', 0, 0, 0, 1, 1, NULL);
        INSERT INTO organization_record_groups VALUES ('record-b', 'record-b');
        INSERT INTO organization_operation_targets VALUES ('operation-a', 'deleted-record', 'organization');").unwrap();
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    catalog
        .inspect_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let mut altered = entries(&archive);
    for entry in altered.iter_mut().filter(|entry| entry["kind"] == "group") {
        entry["values"][1] = if entry["values"][0] == "record-a" {
            json!("record-b")
        } else {
            json!("record-a")
        };
    }
    write_archive(&archive, &altered);
    assert_eq!(
        catalog
            .inspect_organization_archive(&archive, &mut |_| true)
            .unwrap_err()
            .code,
        "organization_archive_records_invalid"
    );
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_inspection_handles_empty_and_sql_like_names_as_data() {
    let directory = tempfile::tempdir().unwrap();
    let catalog =
        super::super::SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    let archive = directory.path().join("empty.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let empty = catalog
        .inspect_organization_archive(&archive, &mut |_| true)
        .unwrap();
    assert_eq!(empty.groups, 0);
    assert_eq!(empty.record_count, 1);
    assert_eq!(empty.active_albums, 0);
    assert!(!empty.has_continuation);
    let mut altered = entries(&archive);
    altered[0]["header"]["organization_revision"] = json!(1);
    altered.insert(1, json!({"type":"row", "kind":"album", "values":["a", "'); DROP TABLE archive_album; --", 1, 0, 0]}));
    write_archive(&archive, &altered);
    assert_eq!(
        catalog
            .inspect_organization_archive(&archive, &mut |_| true)
            .unwrap()
            .active_albums,
        1
    );
    assert_no_scratch(directory.path());
}

#[test]
fn organization_archive_inspection_cancels_while_staging_without_touching_input_or_catalog() {
    let directory = tempfile::tempdir().unwrap();
    let catalog =
        super::super::SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    let archive = directory.path().join("many.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let mut altered = entries(&archive);
    altered[0]["header"]["organization_revision"] = json!(1);
    altered.splice(
        1..1,
        (0..512).map(|number| {
            json!({"type":"row", "kind":"album", "values":[format!("album-{number}"), "测试", 1, 0, 0]})
        }),
    );
    write_archive(&archive, &altered);
    let before = fs::read(&archive).unwrap();
    let record_count = altered
        .iter()
        .filter(|entry| entry["type"] == "row")
        .count() as u64;
    for cancel_at in [256, record_count] {
        let failure = catalog
            .inspect_organization_archive(&archive, &mut |progress| {
                progress.completed_units < cancel_at
            })
            .unwrap_err();
        assert_eq!(failure.code, "organization_archive_cancelled");
        assert_eq!(before, fs::read(&archive).unwrap());
        assert_no_scratch(directory.path());
    }
    assert_eq!(
        catalog
            .inspect_organization_archive(&archive, &mut |_| true)
            .unwrap()
            .active_albums,
        512
    );
    assert_eq!(
        catalog
            .connection
            .query_row("SELECT COUNT(*) FROM organization_albums", [], |row| row
                .get::<_, i64>(0))
            .unwrap(),
        0
    );
    assert_no_scratch(directory.path());
}

#[cfg(windows)]
#[test]
fn organization_archive_inspection_holds_input_against_concurrent_writers() {
    let (directory, catalog) = fixture();
    let archive = directory.path().join("held.ame-backup");
    catalog
        .export_organization_archive(&archive, &mut |_| true)
        .unwrap();
    let input = input::open(&archive).unwrap();
    assert!(fs::OpenOptions::new().write(true).open(&archive).is_err());
    drop(input);
    let writer = fs::OpenOptions::new().write(true).open(&archive).unwrap();
    assert_eq!(
        catalog
            .inspect_organization_archive(&archive, &mut |_| true)
            .unwrap_err()
            .code,
        "organization_archive_io"
    );
    drop(writer);
    catalog
        .inspect_organization_archive(&archive, &mut |_| true)
        .unwrap();
    assert_no_scratch(directory.path());
}
