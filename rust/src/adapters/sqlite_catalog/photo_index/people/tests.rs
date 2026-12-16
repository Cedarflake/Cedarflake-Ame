use super::*;
use crate::adapters::sqlite_catalog::organization::tests::fixture;
use crate::application::photo_index::people::assign;
use crate::domain::{GalleryCollection, GalleryQuery, photo_index::PhotoObservation};
use crate::ports::photo_index::PhotoIndexStore;
use std::sync::atomic::AtomicBool;

fn face(axis: usize) -> FaceEvidence {
    let mut features = vec![0.; 128];
    features[axis] = 1.;
    FaceEvidence {
        rect: [0.1, 0.2, 0.4, 0.6],
        features,
        confidence: 0.95,
        person: None,
    }
}

fn add(db: &mut SqliteCatalog, location: &str, mut faces: Vec<FaceEvidence>) -> u64 {
    let candidate = db.index_candidate(KIND, location).unwrap().unwrap();
    assign(db, &mut faces, &AtomicBool::new(false)).unwrap();
    db.record_observation(
        KIND.policy(false),
        "run",
        &candidate.location,
        Ok(&PhotoObservation::People(faces)),
    )
    .unwrap()
    .unwrap()
}

#[test]
fn people_albums_are_private_opt_in_and_stable_across_restart() {
    let (dir, mut db) = fixture();
    assert!(!db.index_enabled(KIND.policy(false)).unwrap());
    let source = db.index_candidate(KIND, "a").unwrap().unwrap().location;
    let observation = PhotoObservation::People(vec![face(0)]);
    assert!(
        db.record_observation(KIND.policy(false), "off", &source, Ok(&observation))
            .unwrap()
            .is_none()
    );
    db.set_index_enabled(KIND, true, false).unwrap();
    let first = add(&mut db, "a", vec![face(0)]);
    let next = add(&mut db, "b", vec![face(0), face(1)]);
    let page = db.people(next, 0).unwrap();
    assert!(db.index_counts(PhotoIndexKind::People).unwrap().has_records);
    assert_eq!(page.people.len(), 2);
    let person = &page.people[0];
    assert_eq!((person.files, person.name.as_str()), (2, ""));
    let id = person.id;
    let version = db.rename_person(id, person.revision, "Alex").unwrap();
    assert!(db.rename_person(id, person.revision, "stale").is_err());
    assert!(db.rename_person(id, version, "bad\nname").is_err());
    db.set_index_enabled(KIND, false, false).unwrap();
    drop(db);
    let mut db = SqliteCatalog::open(dir.path().join("catalog.sqlite3")).unwrap();
    assert!(!db.index_enabled(KIND.policy(false)).unwrap());
    let page = db.people(first, 0).unwrap();
    assert_eq!(page.people.len(), 1);
    assert_eq!(page.people[0].name, "Alex");
    let mut query = GalleryQuery {
        collection: GalleryCollection::Person {
            person_id: id,
            cursor: first,
        },
        ..Default::default()
    };
    assert_eq!(
        db.load_snapshot(10, &query, "q1", None, None, None)
            .unwrap()
            .assets
            .len(),
        1
    );
    query.collection = GalleryCollection::Person {
        person_id: id,
        cursor: next,
    };
    assert_eq!(
        db.load_snapshot(10, &query, "q2", None, None, None)
            .unwrap()
            .assets
            .len(),
        2
    );
    assert!(
        crate::domain::rule_album::RuleAlbumCriteria {
            query: query.clone(),
            description: None
        }
        .validate()
        .is_err()
    );
    db.connection.execute("UPDATE asset_locations SET source_generation=source_generation+1 WHERE location_id='a'",[]).unwrap();
    assert_eq!(db.people(next, 0).unwrap().people[0].files, 1);
    assert_eq!(db.discard_retired(KIND).unwrap(), 1);
    db.set_index_enabled(PhotoIndexKind::Text, true, false)
        .unwrap();
    db.set_index_enabled(KIND, false, true).unwrap();
    assert!(
        db.index_enabled(PhotoIndexKind::Text.policy(false))
            .unwrap()
    );
    assert!(!db.people(next, 0).unwrap().has_records);
    assert!(!db.index_counts(PhotoIndexKind::People).unwrap().has_records);
    assert!(db.rename_person(id, version, "lost").is_err());
    for table in ["people_groups", "people_members", "people_bands"] {
        let count: i64 = db
            .connection
            .query_row(&format!("SELECT COUNT(*) FROM {table}"), [], |r| r.get(0))
            .unwrap();
        assert_eq!(count, 0);
    }
    assert!(
        db.load_snapshot(10, &query, "q3", None, None, None)
            .unwrap()
            .assets
            .is_empty()
    );
    db.set_index_enabled(KIND, true, false).unwrap();
    let current = add(&mut db, "a", vec![face(0)]);
    let fresh = db.people(current, 0).unwrap();
    assert_ne!(fresh.people[0].id, id);
    assert_eq!(fresh.people[0].name, "");
}

#[test]
fn people_frames_cannot_assign_groups_and_two_faces_cannot_claim_one_group() {
    let (_dir, mut db) = fixture();
    db.set_index_enabled(KIND, true, false).unwrap();
    add(&mut db, "a", vec![face(0)]);
    let mut faces = [face(0), face(0)];
    assign(&db, &mut faces, &AtomicBool::new(false)).unwrap();
    assert!(faces[0].person.is_some());
    assert!(faces[1].person.is_none());
    let incoming: FaceEvidence =
        serde_json::from_str(&serde_json::to_string(&faces[0]).unwrap()).unwrap();
    assert!(incoming.person.is_none());
    assert!(assign(&db, &mut faces, &AtomicBool::new(true)).is_err());
    let mut invalid = face(2);
    invalid.features[2] = 0.1;
    assert!(!invalid.valid());
    db.connection
        .execute(
            "UPDATE asset_locations SET source_generation=source_generation+1",
            [],
        )
        .unwrap();
    assert!(db.references(&face(0).features).unwrap().is_empty());
    assert_eq!(db.discard_retired(KIND).unwrap(), 1);
    assert!(!db.people(0, 0).unwrap().has_records);
}

#[test]
fn people_candidates_keep_the_nearest_band_match_above_the_exhaustive_limit() {
    let (_dir, mut db) = fixture();
    let names: Vec<_> = (0..17).map(|i| format!("frame-{i}")).collect();
    let locations: Vec<_> = names
        .iter()
        .enumerate()
        .map(|(i, name)| (name.as_str(), None, i as i64 + 1))
        .collect();
    crate::adapters::sqlite_catalog::tests::publish_gallery_fixture(
        &mut db,
        "scan-many",
        "root-many",
        "E:\\Fixture",
        &locations,
    );
    db.set_index_enabled(KIND, true, false).unwrap();
    let mut target = face(0);
    target.features[0] = -1.;
    let mut cursor = 0;
    for (i, name) in names.iter().enumerate() {
        let location = db.index_candidate(KIND, name).unwrap().unwrap().location;
        let mut detections: Vec<_> = (0..16).map(|_| face(0)).collect();
        if i == 16 {
            detections[15].features[0] = -1.;
        }
        cursor = db
            .record_observation(
                KIND.policy(false),
                "crowds",
                &location,
                Ok(&PhotoObservation::People(detections)),
            )
            .unwrap()
            .unwrap();
    }
    let candidates = db.references(&target.features).unwrap();
    assert_eq!(candidates.len(), 256);
    assert_eq!(candidates[0].features, target.features);
    let first = db.people(cursor, 0).unwrap();
    assert_eq!(first.next_offset, Some(24));
    let next = db.people(cursor, first.next_offset.unwrap()).unwrap();
    assert_ne!(next.people[0].id, first.people[0].id);
    let last = db.people(cursor, 264).unwrap();
    assert_eq!(last.people.len(), 8);
    assert_eq!(last.people.last().unwrap().id, candidates[0].id);
    assert_eq!(last.next_offset, None);
}
