use super::*;

#[test]
fn removal_before_creation_preserves_the_moved_asset_and_later_deletion_still_removes_it() {
    let source = tempdir().unwrap();
    write_png(&source.path().join("old.png"), 2, 2, [10, 20, 30]);
    let mut fixture = seed_catalog(source, &["old.png"]);
    let before = fixture.location("old.png").unwrap();
    let destination = fixture.source.path().join("new");
    fs::create_dir(&destination).unwrap();
    fs::rename(
        fixture.source.path().join("old.png"),
        destination.join("moved.png"),
    )
    .unwrap();

    fixture.enqueue(&[intent(&fixture.root_id, "old.png", None, 1)]);
    let report = fixture.process();
    assert_eq!(report.completed_count, 1);
    assert_eq!(report.retried_count, 0);
    assert!(fixture.location("old.png").is_none());
    let moved = fixture.location("new/moved.png").unwrap();
    assert_eq!(moved.asset_id, before.asset_id);
    assert_eq!(moved.file_identity, before.file_identity);

    fixture.enqueue(&[intent(&fixture.root_id, "new/moved.png", None, 2)]);
    assert_eq!(fixture.process().completed_count, 1);
    assert_eq!(
        fixture.location("new/moved.png").unwrap().asset_id,
        before.asset_id
    );
    fs::remove_file(destination.join("moved.png")).unwrap();
    fixture.enqueue(&[intent(&fixture.root_id, "new/moved.png", None, 3)]);
    assert_eq!(fixture.process().completed_count, 1);
    assert!(fixture.location("new/moved.png").is_none());
}

#[test]
fn creation_before_removal_does_not_leave_the_old_location_visible() {
    let source = tempdir().unwrap();
    write_png(&source.path().join("old.png"), 2, 2, [10, 20, 30]);
    let mut fixture = seed_catalog(source, &["old.png"]);
    let before = fixture.location("old.png").unwrap();
    fs::rename(
        fixture.source.path().join("old.png"),
        fixture.source.path().join("new.png"),
    )
    .unwrap();
    fixture.enqueue(&[intent(&fixture.root_id, "new.png", None, 1)]);
    assert_eq!(fixture.process().completed_count, 1);
    assert_eq!(
        fixture.location("new.png").unwrap().asset_id,
        before.asset_id
    );
    fixture.enqueue(&[intent(&fixture.root_id, "old.png", None, 2)]);
    assert_eq!(fixture.process().completed_count, 1);
    assert!(fixture.location("old.png").is_none());
    assert_eq!(
        fixture.location("new.png").unwrap().asset_id,
        before.asset_id
    );
}

#[test]
fn delayed_rename_preserves_the_original_when_either_name_is_reused() {
    use LibraryChangeScope::{Path, Subtree};

    let replacement = Some((3, 4));
    let staging = Some((7, 8));
    for (scope, intermediate_name, at_original, at_staging) in [
        (Path, "staging.png", None, None),
        (Path, "staging.png", None, staging),
        (Path, "staging.png", replacement, staging),
        (Path, "ORIGINAL.png", replacement, None),
        (Subtree, "staging.png", None, None),
        (Subtree, "staging.png", replacement, None),
    ] {
        let source = tempdir().unwrap();
        let original = source.path().join("original.png");
        let intermediate = source.path().join(intermediate_name);
        let final_path = source.path().join("照片.png");
        write_png(&original, 5, 3, [80, 60, 40]);
        let mut fixture = seed_catalog(source, &["original.png"]);
        let before = fixture.location("original.png").unwrap();
        let bytes = fs::read(&original).unwrap();

        fs::rename(&original, &intermediate).unwrap();
        let mut first = intent(&fixture.root_id, intermediate_name, Some("original.png"), 1);
        first.scope = scope;
        fixture.enqueue(&[first]);
        fs::rename(&intermediate, &final_path).unwrap();
        if let Some((width, height)) = at_original {
            write_png(&original, width, height, [30, 40, 50]);
        }
        if let Some((width, height)) = at_staging {
            write_png(&intermediate, width, height, [10, 20, 30]);
        }

        let report = if scope == Path {
            fixture.process()
        } else {
            process_subtree(&mut fixture)
        };
        assert_eq!((report.completed_count, report.retried_count), (1, 0));
        let catalog_path = fixture.catalog.catalog_path().to_path_buf();
        drop(fixture.catalog);
        fixture.catalog = SqliteCatalog::open(catalog_path).unwrap();
        let moved = fixture.location("照片.png").expect("second move");
        assert_eq!(moved.asset_id, before.asset_id);
        assert_eq!(moved.file_identity, before.file_identity);

        fixture.enqueue(&[intent(
            &fixture.root_id,
            "照片.png",
            Some(intermediate_name),
            2,
        )]);
        let second = fixture.process();
        assert_eq!((second.completed_count, second.retried_count), (1, 0));
        assert_eq!(
            fixture.location("照片.png").unwrap().asset_id,
            before.asset_id
        );
        for (name, expected) in [("original.png", at_original), ("staging.png", at_staging)] {
            let size = fixture.location(name).map(|replacement| {
                assert_ne!(replacement.asset_id, before.asset_id);
                (replacement.width, replacement.height)
            });
            assert_eq!(size, expected, "{scope:?} {intermediate_name} {name}");
        }
        assert_eq!(fs::read(final_path).unwrap(), bytes);
    }
}

fn process_subtree(fixture: &mut CatalogFixture) -> crate::domain::IncrementalLibraryChangeReport {
    process_ready_authoritative_library_change_cancellable(
        &mut fixture.catalog,
        &fixture.root_id,
        LibraryRootGeneration::initial(),
        2_000,
        policy(),
        AuthoritativeRecoveryPolicy::default(),
        &AtomicBool::new(false),
    )
    .unwrap()
    .incremental
}

#[test]
fn moved_file_stays_visible_while_its_contents_are_incomplete() {
    let source = tempdir().expect("source directory");
    let original = source.path().join("before.png");
    let destination = source.path().join("after.png");
    write_png(&original, 5, 3, [80, 60, 40]);
    let mut fixture = seed_catalog(source, &["before.png"]);
    let before = publish_ready_preview(&mut fixture, "before.png", "pre-move-preview");
    fs::rename(&original, &destination).unwrap();
    fs::write(&destination, b"interrupted write").unwrap();

    fixture.enqueue(&[intent(&fixture.root_id, "before.png", None, 1)]);
    let first = fixture.process();
    assert_eq!((first.completed_count, first.retried_count), (1, 0));
    assert!(fixture.location("before.png").is_none());
    let moved = fixture
        .location("after.png")
        .expect("known image placeholder");
    assert_eq!(moved.asset_id, before.location.asset_id);
    assert_eq!(moved.file_identity, before.location.file_identity);
    assert!(moved.source_generation > before.location.source_generation);
    assert_eq!(moved.preview_status, PreviewStatus::Failed);
    assert!(moved.preview_path.is_empty());
    assert_eq!(
        preview_owner_count(&fixture.catalog, &before.artifact.artifact_key),
        0
    );
    let paths = ["before.png".to_owned(), "after.png".to_owned()];
    assert!(
        fixture
            .catalog
            .load_terminal_media_evidence_by_relative_paths(&fixture.root_id, &paths)
            .unwrap()
            .is_empty()
    );

    fixture.enqueue(&[intent(&fixture.root_id, "after.png", None, 2)]);
    assert_eq!(fixture.process().completed_count, 1);
    let evidence = fixture
        .catalog
        .load_terminal_media_evidence_by_relative_paths(&fixture.root_id, &paths)
        .unwrap();
    assert_eq!(evidence.len(), 1);
    assert_eq!(evidence[0].relative_path, "after.png");
    assert_eq!(fs::read(&destination).unwrap(), b"interrupted write");

    write_png(&destination, 2, 7, [10, 20, 30]);
    let repaired_bytes = fs::read(&destination).unwrap();
    fixture.enqueue(&[intent(&fixture.root_id, "after.png", None, 3)]);
    assert_eq!(fixture.process().completed_count, 1);
    let repaired = fixture.location("after.png").unwrap();
    assert_eq!(repaired.asset_id, before.location.asset_id);
    assert!(repaired.source_generation > moved.source_generation);
    assert_eq!((repaired.width, repaired.height), (2, 7));
    assert_eq!(repaired.preview_status, PreviewStatus::Pending);
    assert!(
        fixture
            .catalog
            .load_terminal_media_evidence_by_relative_paths(&fixture.root_id, &paths)
            .unwrap()
            .is_empty()
    );
    assert_eq!(fs::read(destination).unwrap(), repaired_bytes);
}

#[test]
fn stale_case_notification_preserves_failed_aliases_and_publishes_a_healthy_peer() {
    let source = tempdir().unwrap();
    let original = source.path().join("original.png");
    let link = source.path().join("link.png");
    let peer = source.path().join("peer.png");
    write_png(&original, 4, 3, [80, 60, 40]);
    fs::hard_link(&original, &link).unwrap();
    let mut fixture = seed_catalog(source, &["original.png", "link.png"]);
    let before = fixture.location("original.png").unwrap();
    fs::write(&original, b"incomplete image").unwrap();
    write_png(&peer, 2, 2, [10, 20, 10]);
    let peer_bytes = fs::read(&peer).unwrap();

    fixture.enqueue(&[
        intent(&fixture.root_id, "Original.png", None, 1),
        intent(&fixture.root_id, "peer.png", None, 2),
    ]);
    let revision = fixture.revision();
    let report = fixture.process();
    assert_eq!((report.completed_count, report.retried_count), (2, 0));
    assert_eq!(report.catalog_revision, revision + 1);
    assert!(fixture.location("Original.png").is_none());
    let healthy = fixture.location("peer.png").unwrap();
    assert_eq!((healthy.width, healthy.height), (2, 2));
    let failed = fixture.location("original.png").unwrap();
    assert!(failed.source_generation > before.source_generation);
    assert!(failed.preview_issue_code.is_some());
    for name in ["original.png", "link.png"] {
        let alias = fixture.location(name).unwrap();
        assert_eq!(alias.preview_status, PreviewStatus::Failed, "{name}");
        assert_eq!(alias.preview_issue_code, failed.preview_issue_code);
        assert_eq!(alias.source_generation, failed.source_generation);
        assert_eq!((alias.width, alias.height), (0, 0));
    }
    let mut alias = intent(&fixture.root_id, "Original.png", None, 3);
    alias.scope = LibraryChangeScope::Subtree;
    fixture.enqueue(&[alias]);
    assert_eq!(process_subtree(&mut fixture).completed_count, 1);
    let aliases = ["original.png".to_owned(), "Original.png".to_owned()];
    assert!(
        fixture
            .catalog
            .load_terminal_media_evidence_by_relative_paths(&fixture.root_id, &aliases)
            .unwrap()
            .is_empty()
    );

    write_png(&link, 6, 7, [90, 30, 60]);
    fixture.enqueue(&[intent(&fixture.root_id, "link.png", None, 4)]);
    assert_eq!(fixture.process().completed_count, 1);
    for name in ["original.png", "link.png"] {
        let alias = fixture.location(name).unwrap();
        assert_eq!(alias.preview_status, PreviewStatus::Pending);
        assert!(alias.preview_issue_code.is_none());
        assert_eq!((alias.width, alias.height), (6, 7));
    }
    assert_eq!(fs::read(peer).unwrap(), peer_bytes);
}

#[test]
fn mixed_path_leases_leave_excess_work_pending_before_the_delta_is_full() {
    let source = tempdir().unwrap();
    write_png(&source.path().join("base.png"), 1, 1, [20, 10, 20]);
    let mut fixture = seed_catalog(source, &["base.png"]);
    let large = LibraryChangeQueuePolicy {
        max_lease_batch: LibraryChangeQueuePolicy::MAX_LEASE_BATCH,
        ..policy()
    };
    // 84 renames can update 252 paths, leaving four places for ordinary changes.
    let mut changes = (1..=84)
        .map(|i| {
            intent(
                &fixture.root_id,
                &format!("to{i}.png"),
                Some(&format!("from{i}.png")),
                i,
            )
        })
        .collect::<Vec<_>>();
    for i in 85..=89 {
        changes.push(intent(&fixture.root_id, &format!("image{i}.png"), None, i));
    }
    fixture
        .catalog
        .enqueue_library_change_intents(&changes, 1_000, large)
        .unwrap();
    let lease = |catalog: &mut SqliteCatalog| {
        catalog
            .lease_path_library_changes(
                &fixture.root_id,
                LibraryRootGeneration::initial(),
                2_000,
                large,
            )
            .unwrap()
    };
    let first = lease(&mut fixture.catalog);
    let second = lease(&mut fixture.catalog);
    assert_eq!(first.len(), 88);
    assert_eq!(second.len(), 1);
    assert_eq!(second[0].change.intent.relative_path, "image89.png");
    assert_eq!(second[0].change.lease_generation, 1);
}

#[test]
fn unicode_case_rename_records_an_incomplete_photo_once() {
    let source = tempdir().unwrap();
    let original = source.path().join("été.png");
    let renamed = source.path().join("ÉTÉ.png");
    write_png(&original, 5, 3, [80, 60, 40]);
    let mut fixture = seed_catalog(source, &["été.png"]);
    let before = fixture.location("été.png").unwrap();
    let intermediate = fixture.source.path().join("temporary.png");
    fs::rename(&original, &intermediate).unwrap();
    fs::rename(&intermediate, &renamed).unwrap();
    fs::write(&renamed, b"incomplete photo").unwrap();

    let mut change = intent(&fixture.root_id, "ÉTÉ.png", Some("été.png"), 1);
    change.scope = LibraryChangeScope::Subtree;
    fixture.enqueue(&[change]);
    let report = process_subtree(&mut fixture);
    assert_eq!(report.completed_count, 1);
    assert_eq!(report.applied_mutation_count, 1);
    assert!(fixture.location("été.png").is_none());
    let updated = fixture.location("ÉTÉ.png").unwrap();
    assert_eq!(updated.asset_id, before.asset_id);
    assert_eq!(updated.preview_status, PreviewStatus::Failed);
    let names = ["été.png".to_owned(), "ÉTÉ.png".to_owned()];
    let evidence = fixture
        .catalog
        .load_terminal_media_evidence_by_relative_paths(&fixture.root_id, &names)
        .unwrap();
    assert_eq!(evidence.len(), 1);
    assert_eq!(evidence[0].relative_path, "ÉTÉ.png");
    assert_eq!(fs::read(&renamed).unwrap(), b"incomplete photo");
}

#[test]
fn subtree_rename_keeps_distinct_hard_link_names_on_inspection_failure() {
    let source = tempdir().unwrap();
    let original = source.path().join("original.png");
    let renamed = source.path().join("linked.png");
    write_png(&original, 2, 3, [10, 20, 30]);
    let mut fixture = seed_catalog(source, &["original.png"]);
    fs::rename(&original, &renamed).unwrap();
    fs::hard_link(&renamed, &original).unwrap();
    fs::write(&renamed, b"partial").unwrap();

    let mut change = intent(&fixture.root_id, "linked.png", Some("original.png"), 1);
    change.scope = LibraryChangeScope::Subtree;
    fixture.enqueue(&[change]);
    let report = process_subtree(&mut fixture);
    assert_eq!(report.completed_count, 1);
    assert_eq!(report.applied_mutation_count, 2);
    for name in ["original.png", "linked.png"] {
        assert_eq!(
            fixture.location(name).unwrap().preview_status,
            PreviewStatus::Failed
        );
    }
}
