use crate::domain::GallerySortKey;
use crate::domain::classification_review::ClassificationReviewFilter;
use crate::domain::organization_queue::OrganizationQueue;

use super::super::organization::tests::fixture;
use super::super::{SqliteCatalog, load_catalog_revision};
use super::*;

fn query() -> GalleryQuery {
    GalleryQuery {
        duplicate_mode: GalleryDuplicateMode::Merged,
        sort_key: GallerySortKey::FileName,
        ..Default::default()
    }
}

fn retain(
    cache: &GalleryProjectionCache,
    catalog: &mut SqliteCatalog,
    query: &GalleryQuery,
    revision: u64,
) -> Arc<GalleryReadProjection> {
    let transaction = catalog.connection.transaction().unwrap();
    let projection = cache
        .load(
            query,
            "query",
            revision,
            || GalleryReadProjection::load(&transaction, query, "query", revision),
            |_| panic!("Expected an uncached selection"),
        )
        .unwrap()
        .unwrap();
    transaction.commit().unwrap();
    projection
}

#[test]
fn classification_edges_retain_ordinary_queries_without_copying_membership() {
    let (_directory, mut catalog) = fixture();
    let cache = GalleryProjectionCache::default();
    let transaction = catalog.connection.transaction().unwrap();
    let revision = load_catalog_revision(&transaction).unwrap();
    transaction.commit().unwrap();
    let queries = [
        (query(), true),
        (
            GalleryQuery {
                collection: GalleryCollection::Favorites,
                ..query()
            },
            true,
        ),
        (
            GalleryQuery {
                collection: GalleryCollection::Album {
                    album_id: "album".into(),
                },
                ..query()
            },
            true,
        ),
        (
            GalleryQuery {
                collection: GalleryCollection::SmartAlbum {
                    category_id: Some("drawing".into()),
                    review: ClassificationReviewFilter::All,
                },
                ..query()
            },
            false,
        ),
        (
            GalleryQuery {
                organization_queue: Some(OrganizationQueue::Pending),
                ..query()
            },
            false,
        ),
    ];
    let projections: Vec<_> = queries
        .iter()
        .map(|(query, _)| retain(&cache, &mut catalog, query, revision))
        .collect();

    for (previous, next) in [(revision, revision + 1), (revision + 1, revision + 3)] {
        cache.classification_committed(previous, next);
        for ((query, retained), projection) in queries.iter().zip(&projections) {
            assert!(cache.membership(query, previous).is_none());
            let current = cache.membership(query, next);
            if *retained {
                assert!(Arc::ptr_eq(&current.unwrap(), projection));
                assert_eq!(projection.timeline.revision, revision);
            } else {
                assert!(current.is_none());
            }
        }
    }
    cache.classification_committed(revision + 3, revision + 3);
    assert!(Arc::ptr_eq(
        &cache.membership(&query(), revision + 3).unwrap(),
        &projections[0],
    ));
}

#[test]
fn a_missing_edge_invalidates_membership_and_late_commits_cannot_restore_it() {
    let (_directory, mut catalog) = fixture();
    let cache = GalleryProjectionCache::default();
    let query = query();
    retain(&cache, &mut catalog, &query, 10);

    cache.classification_committed(11, 12);
    assert!(cache.membership(&query, 10).is_none());
    assert!(cache.membership(&query, 12).is_none());
    let current = retain(&cache, &mut catalog, &query, 12);
    cache.classification_committed(10, 11);
    assert!(Arc::ptr_eq(
        &cache.membership(&query, 12).unwrap(),
        &current,
    ));
    assert!(cache.membership(&query, 11).is_none());

    cache.classification_committed(13, 14);
    assert!(cache.membership(&query, 12).is_none());
    assert!(cache.membership(&query, 14).is_none());
}

#[test]
fn a_read_completed_after_classification_cannot_replace_newer_membership() {
    let (_directory, mut catalog) = fixture();
    let cache = GalleryProjectionCache::default();
    let query = query();
    let transaction = catalog.connection.transaction().unwrap();
    let revision = load_catalog_revision(&transaction).unwrap();
    let previous = GalleryReadProjection::load(&transaction, &query, "query", revision)
        .unwrap()
        .unwrap();
    let current = GalleryReadProjection::load(&transaction, &query, "query", revision + 1)
        .unwrap()
        .unwrap();
    let mut admitted = None;

    let completed = cache
        .load(
            &query,
            "query",
            revision,
            || {
                cache.classification_committed(revision, revision + 1);
                admitted = cache
                    .load(
                        &query,
                        "query",
                        revision + 1,
                        || Ok(Some(current)),
                        |_| panic!("The newer selection is not cached yet"),
                    )
                    .unwrap();
                Ok(Some(previous))
            },
            |_| panic!("The older selection is still in flight"),
        )
        .unwrap()
        .unwrap();

    assert_eq!(completed.timeline.revision, revision);
    assert!(cache.membership(&query, revision).is_none());
    let retained = cache.membership(&query, revision + 1).unwrap();
    assert!(Arc::ptr_eq(&retained, &admitted.unwrap()));
    assert!(!Arc::ptr_eq(&retained, &completed));
    transaction.commit().unwrap();
}
