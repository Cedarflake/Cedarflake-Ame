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
    assert!(!db.index_enabled(TEXT).unwrap());
    let a = db.index_candidate(TEXT, "a").unwrap().unwrap().location;
    let c = db.index_candidate(TEXT, "c").unwrap().unwrap().location;
    assert_eq!(
        db.record_observation(TEXT, "test", &a, Ok(&label()))
            .unwrap(),
        None
    );
    db.set_index_enabled(TEXT, true, false).unwrap();
    let cursor = db
        .record_observation(TEXT, "test", &a, Ok(&label()))
        .unwrap()
        .unwrap();
    assert!(db.index_candidate(TEXT, "a").unwrap().is_none());
    db.record_observation(TEXT, "next", &c, Ok(&label()))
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
        db.record_observation(TEXT, "stale", &a, Ok(&label()))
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
    db.record_observation(TEXT, "run", &a, Err("blocked"))
        .unwrap()
        .unwrap();
    assert_eq!(db.index_counts(TEXT).unwrap().skipped, 1);
    db.retry_skipped(TEXT).unwrap();
    assert_eq!(db.index_page(TEXT, true, 0).unwrap().len(), 1);
    db.record_observation(TEXT, "next", &a, Ok(&label()))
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
