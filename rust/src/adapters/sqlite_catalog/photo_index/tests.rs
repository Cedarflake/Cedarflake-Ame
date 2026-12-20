use super::*;
use crate::domain::GalleryQuery;
use crate::domain::photo_index::PhotoTextLine;

const TEXT: PhotoIndexKind = PhotoIndexKind::Text;
fn ids(db: &mut SqliteCatalog, query: &GalleryQuery) -> Vec<String> {
    db.load_snapshot(10, query, "query", None, None, None)
        .unwrap()
        .assets
        .into_iter()
        .map(|a| a.source.location_id)
        .collect()
}
fn label() -> PhotoObservation {
    PhotoObservation::Text(vec![PhotoTextLine {
        text: "Ame 猫咪 日本語".into(),
        cuts: Vec::new(),
        vertical: false,
        confidence: 0.95,
        left: 0.,
        top: 0.1,
        right: 0.9,
        bottom: 0.2,
    }])
}

#[test]
fn photo_index_snapshot_and_text_search_are_generation_and_scope_bound() {
    let (_dir, mut db) = super::super::organization::tests::fixture();
    assert!(!db.index_enabled(TEXT.policy(false)).unwrap());
    let a = db.index_candidate(TEXT, "a").unwrap().unwrap().location;
    let c = db.index_candidate(TEXT, "c").unwrap().unwrap().location;
    assert_eq!(
        db.record_observation(TEXT.policy(false), "test", &a, Ok(&label()))
            .unwrap(),
        None
    );
    db.set_index_enabled(TEXT, true, false).unwrap();
    let cursor = db
        .record_observation(TEXT.policy(false), "test", &a, Ok(&label()))
        .unwrap()
        .unwrap();
    assert!(db.index_candidate(TEXT, "a").unwrap().is_none());
    db.record_observation(TEXT.policy(false), "next", &c, Ok(&label()))
        .unwrap()
        .unwrap();
    let mut query = GalleryQuery::default();
    for term in ["猫咪", "日本語", "AME", "me 猫"] {
        query.metadata_filter.image_text = term.to_owned();
        query.metadata_filter.image_text_cursor = Some(cursor);
        assert_eq!(ids(&mut db, &query), ["a"]);
    }
    query.metadata_filter.image_text_cursor = Some(db.index_counts(TEXT).unwrap().cursor);
    assert_eq!(ids(&mut db, &query).len(), 2);
    query.root_id = Some(a.root_id.clone());
    assert_eq!(ids(&mut db, &query), ["a"]);
    query.search_text = "unrelated".to_owned();
    assert!(ids(&mut db, &query).is_empty());
    query.search_text.clear();
    assert_eq!(
        db.photo_text("a", a.source_generation)
            .unwrap()
            .unwrap()
            .lines
            .len(),
        1
    );
    db.connection.execute("UPDATE asset_locations SET source_generation=source_generation+1 WHERE location_id='a'",[]).unwrap();
    assert!(ids(&mut db, &query).is_empty());
    assert!(db.photo_text("a", a.source_generation).unwrap().is_none());
    assert_eq!(
        db.record_observation(TEXT.policy(false), "stale", &a, Ok(&label()))
            .unwrap(),
        None
    );
    assert_eq!(db.discard_retired(TEXT).unwrap(), 1);
}

#[test]
fn photo_index_queue_prioritizes_screenshots_retries_skips_and_erases_terms() {
    let (_dir, mut db) = super::super::organization::tests::fixture();
    db.connection
        .execute(
            "UPDATE asset_locations SET relative_path='Screenshots/画面.png' WHERE location_id='a'",
            [],
        )
        .unwrap();
    db.set_index_enabled(TEXT, true, false).unwrap();
    let priority = db.index_page(TEXT, true, 0).unwrap();
    assert_eq!(priority.len(), 1);
    assert_eq!(priority[0].location_id, "a");
    let a = db.index_candidate(TEXT, "a").unwrap().unwrap().location;
    db.record_observation(TEXT.policy(false), "run", &a, Err("blocked"))
        .unwrap()
        .unwrap();
    assert_eq!(db.index_counts(TEXT).unwrap().skipped, 1);
    db.retry_skipped(TEXT).unwrap();
    assert_eq!(db.index_page(TEXT, true, 0).unwrap().len(), 1);
    db.record_observation(TEXT.policy(false), "next", &a, Ok(&label()))
        .unwrap()
        .unwrap();
    db.set_index_enabled(TEXT, false, false).unwrap();
    assert_eq!(db.index_counts(TEXT).unwrap().completed, 1);
    db.set_index_enabled(TEXT, false, true).unwrap();
    let remaining: i64 = db
        .connection
        .query_row(
            "SELECT count(*) FROM photo_text_terms WHERE photo_text_terms MATCH 'ame'",
            [],
            |r| r.get(0),
        )
        .unwrap();
    assert_eq!(remaining, 0);
    assert!(db.photo_text("a", a.source_generation).unwrap().is_none());
}

fn quality_sample() -> PhotoObservation {
    PhotoObservation::Quality(crate::domain::photo_quality::PhotoQuality {
        width: 120,
        height: 90,
        detail: Some(270),
        dark: 0,
        bright: 0,
        mean: 125,
    })
}

#[test]
fn quality_filter_freezes_publication_and_keeps_recognized_text_when_cleared() {
    use crate::domain::photo_quality::{QualityFilter, QualityIssue};
    let (_dir, mut db) = super::super::organization::tests::fixture();
    let kind = PhotoIndexKind::Quality;
    db.set_index_enabled(kind, true, false).unwrap();
    db.set_index_enabled(TEXT, true, false).unwrap();
    let a = db.index_candidate(kind, "a").unwrap().unwrap().location;
    let b = db.index_candidate(kind, "b").unwrap().unwrap().location;
    let value = quality_sample();
    let cursor = db
        .record_observation(kind.policy(false), "analysis", &a, Ok(&value))
        .unwrap()
        .unwrap();
    let current = db
        .record_observation(kind.policy(false), "analysis", &b, Ok(&value))
        .unwrap()
        .unwrap();
    let summary = db.index_counts(kind).unwrap();
    assert_eq!(summary.cursor, current);
    let counts = summary.quality_counts.unwrap();
    assert_eq!(
        (
            counts.small,
            counts.soft_focus,
            counts.underexposed,
            counts.overexposed
        ),
        (2, 2, 0, 0)
    );
    let mut live = crate::domain::photo_quality::PhotoQualityCounts::default();
    if let PhotoObservation::Quality(reading) = &value {
        live.include(reading);
        live.include(reading);
    }
    assert_eq!(counts, live);
    let mut query = GalleryQuery::default();
    query.metadata_filter.quality = Some(QualityFilter {
        issue: QualityIssue::Small,
        cursor,
    });
    assert_eq!(ids(&mut db, &query), ["a"]);
    query.metadata_filter.quality = Some(QualityFilter {
        issue: QualityIssue::SoftFocus,
        cursor: current,
    });
    assert_eq!(ids(&mut db, &query).len(), 2);
    query.metadata_filter.image_text = "ame".into();
    query.metadata_filter.image_text_cursor = db
        .record_observation(TEXT.policy(false), "text", &b, Ok(&label()))
        .unwrap();
    assert_eq!(ids(&mut db, &query), ["b"]);
    db.set_index_enabled(kind, false, true).unwrap();
    assert!(ids(&mut db, &query).is_empty());
    assert_eq!(
        db.index_counts(kind).unwrap().quality_counts,
        Some(Default::default())
    );
    assert_eq!(db.index_counts(TEXT).unwrap().quality_counts, None);
    query.metadata_filter.quality = None;
    assert_eq!(ids(&mut db, &query), ["b"]);
}

#[test]
fn photo_index_places_reject_stale_fixes_and_do_not_include_untagged_files() {
    use crate::domain::photo_place::{LocatedPhoto, PhotoCoordinates, PhotoPlace, PlaceFilter};

    let (_dir, mut db) = super::super::organization::tests::fixture();
    let kind = PhotoIndexKind::Places;
    assert!(!db.index_enabled(kind.policy(false)).unwrap());
    db.set_index_enabled(kind, true, false).unwrap();
    let a = db.index_candidate(kind, "a").unwrap().unwrap().location;
    let b = db.index_candidate(kind, "b").unwrap().unwrap().location;
    let c = db.index_candidate(kind, "c").unwrap().unwrap().location;
    let fix = LocatedPhoto {
        area_id: 1_159_151_609,
        coordinates: PhotoCoordinates {
            latitude_e5: 3_568_696,
            longitude_e5: 13_974_946,
        },
    };
    let location = PhotoObservation::Location(Some(fix));
    db.record_observation(
        kind.policy(false),
        "first",
        &b,
        Ok(&PhotoObservation::Location(None)),
    )
    .unwrap()
    .unwrap();
    let cursor = db
        .record_observation(kind.policy(false), "first", &a, Ok(&location))
        .unwrap()
        .unwrap();
    let next = db
        .record_observation(kind.policy(false), "second", &c, Ok(&location))
        .unwrap()
        .unwrap();
    let first = db.place_summaries(cursor, 0).unwrap();
    assert_eq!(first.len(), 1);
    assert_eq!(first[0].area_id, fix.area_id);
    assert_eq!(first[0].files, 1);
    assert_eq!(first[0].cover.location_id, a.location_id);
    let current = db.place_summaries(next, 0).unwrap();
    assert_eq!(current.len(), 1);
    assert_eq!(current[0].files, 2);
    assert!(db.place_summaries(next, 1).unwrap().is_empty());
    let mut query = GalleryQuery::default();
    query.metadata_filter.place = Some(PlaceFilter {
        area: PhotoPlace {
            id: fix.area_id,
            center: fix.coordinates,
            english: "Tokyo".into(),
            chinese: "东京".into(),
            japanese: "東京".into(),
        },
        cursor,
    });
    assert_eq!(ids(&mut db, &query), ["a"]);
    query.metadata_filter.place.as_mut().unwrap().cursor = next;
    assert_eq!(ids(&mut db, &query).len(), 2);
    query.root_id = Some(a.root_id.clone());
    assert_eq!(ids(&mut db, &query), ["a"]);
    db.set_index_enabled(kind, false, false).unwrap();
    assert_eq!(
        db.photo_coordinates("a", a.source_generation).unwrap(),
        Some(fix.coordinates)
    );
    db.connection.execute("UPDATE asset_locations SET source_generation=source_generation+1 WHERE location_id='a'",[]).unwrap();
    assert_eq!(
        db.photo_coordinates("a", a.source_generation).unwrap(),
        None
    );
    assert!(ids(&mut db, &query).is_empty());
    let remaining = db.place_summaries(next, 0).unwrap();
    assert_eq!(remaining.len(), 1);
    assert_eq!(remaining[0].files, 1);
    assert_eq!(remaining[0].cover.location_id, c.location_id);
    assert_eq!(remaining[0].cover.source_generation, c.source_generation);
    assert!(db.place_summaries(cursor, 0).unwrap().is_empty());
    db.set_index_enabled(kind, false, true).unwrap();
    assert!(db.place_summaries(next, 0).unwrap().is_empty());
    assert_eq!(
        db.photo_coordinates("c", c.source_generation).unwrap(),
        None
    );
}

#[test]
fn photo_index_defaults_follow_the_edition_and_respect_saved_choices() {
    use PhotoIndexKind::{People, Places, Quality};
    let (_dir, mut db) = super::super::organization::tests::fixture();
    for (kind, value) in [
        (TEXT, label()),
        (People, PhotoObservation::People(vec![])),
        (Places, PhotoObservation::Location(None)),
        (Quality, quality_sample()),
    ] {
        let installed = kind.policy(true);
        let portable = kind.policy(false);
        assert_eq!(installed.bundled, matches!(kind, TEXT | People));
        assert!(!portable.bundled);
        assert!(db.index_enabled(installed).unwrap());
        assert!(!db.index_enabled(portable).unwrap());
        let a = db.index_candidate(kind, "a").unwrap().unwrap().location;
        let b = db.index_candidate(kind, "b").unwrap().unwrap().location;
        assert!(
            db.record_observation(portable, "off", &a, Ok(&value))
                .unwrap()
                .is_none()
        );
        assert!(
            db.record_observation(installed, "default", &a, Ok(&value))
                .unwrap()
                .is_some()
        );
        assert!(!db.index_enabled(portable).unwrap());
        db.set_index_enabled(kind, false, false).unwrap();
        assert!(!db.index_enabled(installed).unwrap());
        assert!(
            db.record_observation(installed, "late", &b, Ok(&value))
                .unwrap()
                .is_none()
        );
        db.set_index_enabled(kind, true, false).unwrap();
        assert!(db.index_enabled(portable).unwrap());
        db.set_index_enabled(kind, false, true).unwrap();
        assert!(!db.index_enabled(installed).unwrap());
        assert_eq!(db.index_counts(kind).unwrap().completed, 0);
    }
}
