use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};

use rusqlite::params;

use crate::domain::exact_duplicate_review::{ExactDuplicatePreference, ExactDuplicateReviewKey};
use crate::domain::exact_duplicates::EXACT_FINGERPRINT_SCHEME;
use crate::domain::similar_images::{
    SIMILARITY_SCHEME, SimilarAnalysisPhase, SimilarAnalysisProgress, SimilarAnalysisRun,
    SimilarEvidence, SimilarVariant, group_id,
};
use crate::ports::exact_duplicate_review::ExactDuplicateReviewRepository;
use crate::ports::similar_images::SimilarAnalysisRepository;

use super::super::super::organization::tests::{fixture, publish, selected};
use super::*;

fn content(digest: char) -> SimilarContentKey {
    SimilarContentKey {
        scheme: EXACT_FINGERPRINT_SCHEME.into(),
        digest: digest.to_string().repeat(64),
        byte_length: 20,
    }
}

fn evidence_fixture() -> (tempfile::TempDir, SqliteCatalog, SimilarAnalysisRun) {
    let (directory, mut catalog) = fixture();
    publish(&mut catalog, "a", 'a');
    publish(&mut catalog, "b", 'a');
    publish(&mut catalog, "c", 'b');
    let run = SimilarAnalysisRun {
        run_id: "review".into(),
        source_run_id: "review-sources".into(),
        started_unix_ms: 1,
    };
    catalog.begin_similarity(&run).unwrap();
    publish_current_evidence(&mut catalog, &run);
    (directory, catalog, run)
}

fn publish_current_evidence(catalog: &mut SqliteCatalog, run: &SimilarAnalysisRun) {
    for source in catalog.load_similarity_sources("").unwrap() {
        let content = source.content.unwrap();
        let words = if content.digest.starts_with('a') {
            [255, 0, 0, 0]
        } else {
            [255, 15, 0, 0]
        };
        catalog
            .publish_similarity(
                run,
                &source.candidate,
                &content,
                &SimilarEvidence::Ready {
                    variants: vec![SimilarVariant {
                        candidate: words,
                        confirmation: [0x55; 32],
                    }],
                },
                &AtomicBool::new(false),
            )
            .unwrap();
    }
}

fn finish(catalog: &mut SqliteCatalog, run: &SimilarAnalysisRun) {
    for _ in 0..100 {
        if !catalog
            .match_similarity_window(run, &AtomicBool::new(false))
            .unwrap()
        {
            let mut progress = SimilarAnalysisProgress::running(run.run_id.clone());
            progress.phase = SimilarAnalysisPhase::Completed;
            catalog.finish_similarity(run, &progress).unwrap();
            return;
        }
    }
    panic!("two-content fixture did not finish");
}

#[test]
fn choices_follow_current_content_and_stale_undo_cannot_remove_a_new_exclusion() {
    let (directory, mut catalog, run) = evidence_fixture();
    finish(&mut catalog, &run);
    let exact_source = selected(&catalog, "b");
    catalog
        .set_duplicate_preference(
            &ExactDuplicateReviewKey {
                digest: content('a').digest,
                byte_length: 20,
            },
            Some(&ExactDuplicatePreference {
                location_id: exact_source.location_id,
                asset_id: exact_source.asset_id,
                source_generation: exact_source.source_generation,
            }),
        )
        .unwrap();
    assert_eq!(
        catalog
            .load_similar_groups(SimilarityDegree::Strict, false, "")
            .unwrap()
            .total_groups,
        0
    );
    let groups = catalog
        .load_similar_groups(SimilarityDegree::Standard, false, "")
        .unwrap();
    assert_eq!(groups.total_groups, 1);
    let group = &groups.groups[0];
    assert_eq!(group.member_count, 2);
    assert_eq!(group.representative.location_id, "b");
    let members = catalog
        .load_similar_members(&group.group_id, SimilarityDegree::Standard, None)
        .unwrap();
    assert_eq!(members.members[0].location_count, 2);
    assert_eq!(members.members[0].candidate.location.location_id, "b");
    assert_eq!(members.members[1].distance, 4);
    let mut context = SimilarReviewContext {
        group_id: group.group_id.clone(),
        degree: SimilarityDegree::Standard,
        revision: 0,
    };
    let selection = SimilarMemberSelection {
        content: content('b'),
        source: selected(&catalog, "c"),
    };
    let choice = catalog
        .prefer_similar_member(&context, &selection, true)
        .unwrap();
    assert_eq!(choice.revision, 1);
    assert_eq!(
        catalog
            .ignore_similar_group(&context, true)
            .unwrap_err()
            .code,
        "similarity_group_changed"
    );
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, false, "")
            .unwrap()
            .groups[0]
            .representative
            .location_id,
        "c"
    );
    context.revision = choice.revision;
    let first_selection = SimilarMemberSelection {
        content: content('a'),
        source: selected(&catalog, "b"),
    };
    context.revision = catalog
        .prefer_similar_member(&context, &first_selection, true)
        .unwrap()
        .revision;
    let members = catalog
        .load_similar_members(&context.group_id, context.degree, None)
        .unwrap();
    assert!(members.members.iter().all(|member| member.preferred));
    let strict = catalog
        .load_similar_members(&context.group_id, SimilarityDegree::Strict, None)
        .unwrap();
    assert_eq!(strict.members.len(), 1);
    assert!(strict.members[0].preferred);
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, false, "")
            .unwrap()
            .groups[0]
            .representative
            .location_id,
        "b"
    );
    let unchanged = catalog
        .prefer_similar_member(&context, &first_selection, true)
        .unwrap();
    assert_eq!(unchanged.revision, context.revision);
    context.revision = catalog
        .prefer_similar_member(&context, &first_selection, false)
        .unwrap()
        .revision;
    let members = catalog
        .load_similar_members(&context.group_id, context.degree, None)
        .unwrap();
    assert!(!members.members[0].preferred);
    assert!(members.members[1].preferred);
    context.revision = catalog
        .ignore_similar_group(&context, true)
        .unwrap()
        .revision;
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, false, "")
            .unwrap()
            .total_groups,
        0
    );
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, true, "")
            .unwrap()
            .total_groups,
        1
    );
    let old = catalog
        .exclude_similar_member(&context, &selection, "old-choice")
        .unwrap();
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, true, "")
            .unwrap()
            .total_groups,
        0
    );
    let undo = catalog.undo_similar_exclusion(&old.undo).unwrap();
    assert!(undo.restored);
    context.revision = undo.decision.revision;
    let new = catalog
        .exclude_similar_member(&context, &selection, "new-choice")
        .unwrap();
    let obsolete = catalog.undo_similar_exclusion(&old.undo).unwrap();
    assert!(!obsolete.restored);
    assert_eq!(obsolete.decision.revision, new.decision.revision);
    drop(catalog);
    let mut catalog = SqliteCatalog::open(directory.path().join("catalog.sqlite3")).unwrap();
    use crate::domain::analysis_settings::LibraryAnalysis;
    use crate::ports::analysis_settings::LibraryAnalysisSettings;
    catalog
        .set_analysis(LibraryAnalysis::Similar, false, false)
        .unwrap();
    assert!(
        catalog
            .inventory(LibraryAnalysis::Similar)
            .unwrap()
            .has_records
    );
    catalog
        .set_analysis(LibraryAnalysis::Similar, false, true)
        .unwrap();
    assert!(
        !catalog
            .inventory(LibraryAnalysis::Similar)
            .unwrap()
            .has_records
    );
    assert!(catalog.analysis_preferences().unwrap().exact);
    catalog
        .set_analysis(LibraryAnalysis::Similar, true, false)
        .unwrap();
    let reanalysis = SimilarAnalysisRun {
        run_id: "compatible-reanalysis".into(),
        source_run_id: "compatible-reanalysis-sources".into(),
        started_unix_ms: 2,
    };
    catalog.begin_similarity(&reanalysis).unwrap();
    publish_current_evidence(&mut catalog, &reanalysis);
    finish(&mut catalog, &reanalysis);
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, true, "")
            .unwrap()
            .total_groups,
        0
    );
    let restored = catalog.undo_similar_exclusion(&new.undo).unwrap();
    assert!(restored.restored);
    let rebuilt = catalog
        .load_similar_groups(context.degree, true, "")
        .unwrap();
    assert_eq!(rebuilt.groups[0].group_id, context.group_id);
    assert_eq!(rebuilt.groups[0].representative.location_id, "c");
    assert!(
        catalog
            .load_similar_members(&context.group_id, context.degree, None)
            .unwrap()
            .members[1]
            .preferred
    );
    context.revision = restored.decision.revision;
    let decision = catalog.ignore_similar_group(&context, false).unwrap();
    context.revision = decision.revision;
    catalog
        .connection
        .execute_batch(
            "UPDATE asset_locations SET source_revision_token = 'changed' WHERE location_id = 'b'",
        )
        .unwrap();
    let members = catalog
        .load_similar_members(&context.group_id, context.degree, None)
        .unwrap();
    assert_eq!(members.members[0].candidate.location.location_id, "a");
    assert_eq!(members.members[0].location_count, 1);
    catalog
        .connection
        .execute_batch(
            "UPDATE asset_locations SET source_revision_token = 'changed' WHERE location_id = 'c'",
        )
        .unwrap();
    assert_eq!(
        catalog
            .prefer_similar_member(&context, &selection, false)
            .unwrap_err()
            .code,
        "similarity_group_changed"
    );
    assert_eq!(
        catalog
            .load_similar_groups(context.degree, false, "")
            .unwrap()
            .total_groups,
        0
    );
    let retained: bool = catalog.connection.query_row(
        "SELECT EXISTS(SELECT 1 FROM similarity_preferences WHERE group_id = ?1 AND digest = ?2)",
        params![context.group_id, content('b').digest], |row| row.get(0),
    ).unwrap();
    assert!(retained);
}

#[test]
fn group_pages_and_seeks_are_bounded_and_exclusions_remain_group_scoped() {
    let (_directory, mut catalog, run) = evidence_fixture();
    let transaction = catalog.begin_write().unwrap();
    for number in 1..=70 {
        let reference = SimilarContentKey {
            scheme: EXACT_FINGERPRINT_SCHEME.into(),
            digest: format!("{number:064x}"),
            byte_length: 20,
        };
        let id = group_id(SIMILARITY_SCHEME, &reference).unwrap();
        transaction
            .execute(
                "INSERT INTO similarity_groups VALUES (?1, ?2, ?3, ?4, ?5)",
                params![
                    id,
                    SIMILARITY_SCHEME,
                    reference.scheme,
                    reference.digest,
                    reference.byte_length as i64
                ],
            )
            .unwrap();
        super::super::evidence::publish(
            &transaction,
            &run,
            &reference,
            &SimilarEvidence::Ready {
                variants: vec![SimilarVariant {
                    candidate: [255, 0, 0, 0],
                    confirmation: [0x55; 32],
                }],
            },
        )
        .unwrap();
        transaction
            .execute(
                "INSERT INTO similarity_members SELECT ?1, evidence_id,
               CASE WHEN digest = ?2 THEN 0 ELSE 4 END, ?4
             FROM similarity_evidence WHERE digest IN (?2, ?3)",
                params![id, content('a').digest, content('b').digest, run.run_id],
            )
            .unwrap();
    }
    transaction.commit().unwrap();
    let first = catalog
        .load_similar_groups(SimilarityDegree::Standard, false, "")
        .unwrap();
    assert_eq!(first.total_groups, 70);
    assert_eq!(first.groups.len(), 64);
    let next = catalog
        .load_similar_groups(
            SimilarityDegree::Standard,
            false,
            first.next_group_id.as_deref().unwrap(),
        )
        .unwrap();
    assert_eq!(next.groups.len(), 6);
    assert!(next.next_group_id.is_none());
    assert!(first.groups.last().unwrap().group_id < next.groups[0].group_id);
    let seek = catalog
        .seek_similar_groups(SimilarityDegree::Standard, false, 999)
        .unwrap();
    assert_eq!(seek.start_index, 64);
    assert_eq!(seek.page.groups[0].group_id, next.groups[0].group_id);
    let context = SimilarReviewContext {
        group_id: first.groups[0].group_id.clone(),
        degree: SimilarityDegree::Standard,
        revision: 0,
    };
    let selection = SimilarMemberSelection {
        content: content('b'),
        source: selected(&catalog, "c"),
    };
    catalog
        .exclude_similar_member(&context, &selection, "one-group-only")
        .unwrap();
    let remaining = catalog
        .load_similar_groups(context.degree, false, "")
        .unwrap();
    assert_eq!(remaining.total_groups, 69);
    assert!(
        !remaining
            .groups
            .iter()
            .any(|group| group.group_id == context.group_id)
    );
    assert_eq!(
        catalog
            .load_similar_members(&first.groups[1].group_id, context.degree, None)
            .unwrap()
            .total_members,
        2
    );
}

#[test]
fn review_reads_do_not_walk_unrelated_fingerprints() {
    let (_directory, mut catalog, run) = evidence_fixture();
    finish(&mut catalog, &run);
    let group = catalog
        .load_similar_groups(SimilarityDegree::Standard, false, "")
        .unwrap()
        .groups
        .remove(0);
    let measure = || {
        let steps = Arc::new(AtomicUsize::new(0));
        let observed = Arc::clone(&steps);
        catalog
            .connection
            .progress_handler(
                1,
                Some(move || {
                    observed.fetch_add(1, Ordering::Relaxed);
                    false
                }),
            )
            .unwrap();
        let result =
            catalog.load_similar_members(&group.group_id, SimilarityDegree::Standard, None);
        let groups = catalog.load_similar_groups(SimilarityDegree::Standard, false, "");
        let ignored = catalog.load_similar_groups(SimilarityDegree::Standard, true, "");
        catalog
            .connection
            .progress_handler(0, None::<fn() -> bool>)
            .unwrap();
        let page = result.unwrap();
        assert_eq!(page.total_members, 2);
        assert_eq!(page.members.len(), 2);
        let groups = groups.unwrap();
        assert_eq!(groups.total_groups, 1);
        assert_eq!(groups.groups[0].group_id, group.group_id);
        let ignored = ignored.unwrap();
        assert_eq!(ignored.total_groups, 0);
        assert!(ignored.groups.is_empty());
        steps.load(Ordering::Relaxed)
    };
    let before = measure();
    catalog
        .connection
        .execute_batch(
            "WITH RECURSIVE unrelated(n) AS (
                 VALUES(1) UNION ALL SELECT n + 1 FROM unrelated WHERE n < 4096
             ), seed AS (SELECT * FROM content_fingerprints LIMIT 1)
             INSERT INTO content_fingerprints
                 (source_generation, scheme, digest, byte_length, run_id)
             SELECT (SELECT MAX(source_generation) FROM content_fingerprints) + n,
                    seed.scheme, printf('%064x', n), seed.byte_length, seed.run_id
             FROM unrelated CROSS JOIN seed",
        )
        .unwrap();
    let after = measure();
    assert!(
        after <= before + 1000,
        "reading the same groups and members must not walk 4096 unrelated fingerprints: {before} -> {after}"
    );
}

#[test]
fn quality_comparison_requires_every_current_member_and_preserves_preference() {
    use crate::domain::photo_index::{PhotoIndexKind, PhotoObservation};
    use crate::domain::photo_quality::{PhotoQuality, QualityAdvantage};
    use crate::ports::photo_index::PhotoIndexStore;
    let (_dir, mut db, run) = evidence_fixture();
    finish(&mut db, &run);
    let degree = SimilarityDegree::Standard;
    let group = db
        .load_similar_groups(degree, false, "")
        .unwrap()
        .groups
        .remove(0);
    let read = |db: &SqliteCatalog| {
        db.load_similar_members(&group.group_id, degree, None)
            .unwrap()
    };
    let initial = read(&db);
    let a = &initial.members[0].candidate.location;
    let b = &initial.members[1].candidate.location;
    let key = SimilarReviewContext {
        group_id: group.group_id.clone(),
        degree,
        revision: initial.decision.revision,
    };
    let choice = SimilarMemberSelection {
        content: initial.members[1].content.clone(),
        source: selected(&db, &b.location_id),
    };
    db.prefer_similar_member(&key, &choice, true).unwrap();
    let kind = PhotoIndexKind::Quality;
    db.set_index_enabled(kind, true, false).unwrap();
    let observation = |detail| {
        PhotoObservation::Quality(PhotoQuality {
            detail: Some(detail),
            mean: 122,
            width: 1024,
            height: 768,
            dark: 0,
            bright: 0,
        })
    };
    db.record_observation(kind.policy(false), "compare", a, Ok(&observation(828)))
        .unwrap()
        .unwrap();
    assert!(read(&db).recommendation.is_none());
    db.record_observation(kind.policy(false), "compare", b, Ok(&observation(230)))
        .unwrap()
        .unwrap();
    let result = read(&db);
    assert_eq!(
        result.recommendation,
        Some((a.location_id.clone(), QualityAdvantage::Detail))
    );
    assert!(result.members[1].preferred);
    assert!(!result.members[0].preferred);
    db.set_index_enabled(kind, false, true).unwrap();
    let cleared = read(&db);
    assert!(cleared.recommendation.is_none());
    assert!(cleared.members[1].preferred);
}
