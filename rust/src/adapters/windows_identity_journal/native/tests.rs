use std::fs;
use std::os::windows::fs::OpenOptionsExt;

use tempfile::tempdir;

use super::*;
use crate::journal_broker::describe_production_persistent_journal_root;

fn reference_for(path: &std::path::Path) -> JournalFileReference {
    let file = open_path(&path.to_string_lossy(), FILE_READ_ATTRIBUTES).unwrap();
    JournalFileReference::from_bytes(&file_info(&file).unwrap().FileId.Identifier).unwrap()
}

#[test]
fn file_and_directory_identities_track_kind_and_membership_after_moving_out() {
    let fixture = tempdir().unwrap();
    let source = fixture.path().join("library");
    fs::create_dir(&source).unwrap();
    let registration = describe_production_persistent_journal_root("root", 1, &source).unwrap();
    let root = NativeRoot::open(&registration.authorization).unwrap();

    for (name, is_directory) in [("single.txt", false), ("photos", true)] {
        let path = source.join(name);
        if is_directory {
            fs::create_dir(&path).unwrap();
        } else {
            fs::write(&path, b"generated metadata fixture").unwrap();
        }
        let reference = reference_for(&path);
        let locations = root.locations(&reference).unwrap().unwrap();
        assert_eq!(locations.len(), 1);
        assert_eq!(locations[0].relative_path, name);
        assert_eq!(locations[0].is_directory, is_directory);
        fs::rename(&path, fixture.path().join(name)).unwrap();
        assert!(root.locations(&reference).unwrap().unwrap().is_empty());
    }
}

#[test]
fn hardlinks_retain_every_root_alias_when_the_primary_name_is_outside() {
    let fixture = tempdir().unwrap();
    let source = fixture.path().join("library");
    fs::create_dir(&source).unwrap();
    let primary = fixture.path().join("primary.txt");
    fs::write(&primary, b"generated metadata fixture").unwrap();
    fs::hard_link(&primary, source.join("first.txt")).unwrap();
    fs::hard_link(&primary, source.join("second.txt")).unwrap();
    let reference = reference_for(&primary);
    let registration = describe_production_persistent_journal_root("root", 1, &source).unwrap();
    let root = NativeRoot::open(&registration.authorization).unwrap();

    let locations = root.locations(&reference).unwrap().unwrap();
    assert_eq!(
        locations
            .iter()
            .map(|location| location.relative_path.as_str())
            .collect::<Vec<_>>(),
        vec!["first.txt", "second.txt"]
    );
    assert_eq!(locations[0].identity, locations[1].identity);
    fs::remove_file(source.join("first.txt")).unwrap();
    let remaining = root.locations(&reference).unwrap().unwrap();
    assert_eq!(remaining.len(), 1);
    assert_eq!(remaining[0].relative_path, "second.txt");
    assert_eq!(remaining[0].identity, locations[0].identity);
}

#[test]
fn exclusive_content_lock_still_allows_attribute_only_identity_resolution() {
    let fixture = tempdir().unwrap();
    let path = fixture.path().join("locked.txt");
    fs::write(&path, b"generated metadata fixture").unwrap();
    let reference = reference_for(&path);
    let registration =
        describe_production_persistent_journal_root("root", 1, fixture.path()).unwrap();
    let root = NativeRoot::open(&registration.authorization).unwrap();
    let held = fs::OpenOptions::new()
        .read(true)
        .share_mode(0)
        .open(&path)
        .unwrap();

    assert_eq!(fs::File::open(&path).unwrap_err().raw_os_error(), Some(32));
    let while_locked = root.locations(&reference).unwrap().unwrap();
    assert_eq!(while_locked.len(), 1);
    assert_eq!(while_locked[0].relative_path, "locked.txt");
    drop(held);
    let locations = root.locations(&reference).unwrap().unwrap();
    assert_eq!(locations.len(), 1);
    assert_eq!(locations[0].relative_path, "locked.txt");
    assert_eq!(locations[0].identity, while_locked[0].identity);
}

#[test]
fn many_external_hardlinks_preserve_contained_aliases_and_unrelated_roots() {
    assert_hardlink_containment(128);
}

#[test]
fn maximum_ntfs_hardlinks_preserve_contained_aliases_and_unrelated_roots() {
    assert_hardlink_containment(1_024);
}

fn assert_hardlink_containment(link_count: usize) {
    let fixture = tempdir().unwrap();
    let source = fixture.path().join("library");
    let outside = fixture.path().join("outside");
    let unrelated = fixture.path().join("unrelated");
    for directory in [&source, &outside, &unrelated] {
        fs::create_dir(directory).unwrap();
    }
    let primary = outside.join("primary.txt");
    fs::write(&primary, b"generated metadata fixture").unwrap();
    for index in 0..link_count - 3 {
        fs::hard_link(&primary, outside.join(format!("alias-{index:04}.txt"))).unwrap();
    }
    fs::hard_link(&primary, source.join("first.txt")).unwrap();
    fs::hard_link(&primary, source.join("second.txt")).unwrap();
    let reference = reference_for(&primary);
    let registration = describe_production_persistent_journal_root("root", 1, &source).unwrap();
    let root = NativeRoot::open(&registration.authorization).unwrap();

    let locations = root.locations(&reference).unwrap().unwrap();
    assert_eq!(
        locations
            .iter()
            .map(|location| location.relative_path.as_str())
            .collect::<Vec<_>>(),
        vec!["first.txt", "second.txt"]
    );
    assert_eq!(locations[0].identity, locations[1].identity);

    let registration =
        describe_production_persistent_journal_root("unrelated", 1, &unrelated).unwrap();
    let unrelated_root = NativeRoot::open(&registration.authorization).unwrap();
    assert!(
        unrelated_root
            .locations(&reference)
            .unwrap()
            .unwrap()
            .is_empty()
    );
}
