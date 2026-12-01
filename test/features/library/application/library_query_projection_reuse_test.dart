import "dart:async";
import "dart:collection";
import "dart:typed_data";

import "package:cedarflake_ame/features/library/application/library_query_projection_cache.dart";
import "package:cedarflake_ame/features/library/application/library_viewport_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/domain/gallery_layout_manifest.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_query_snapshot.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/domain/library_time_snapshot.dart";
import "package:flutter_test/flutter_test.dart";

const _gallery = LibraryGalleryQuery();
const _album = LibraryGalleryQuery(
  collection: LibraryGalleryCollection.album("album"),
);
const _favorites = LibraryGalleryQuery(
  collection: LibraryGalleryCollection.favorites(),
);

void main() {
  test("gallery album gallery reuses layout only after a fresh page", () async {
    final initial = _projection("gallery");
    final album = _projection("album");
    final fixture = _Fixture(initial);
    addTearDown(fixture.dispose);
    fixture.catalog.snapshots.add(Future.value(album));
    expect(await fixture.viewport.updateQuery(_album), isTrue);
    expect(fixture.state.layoutManifest, same(album.layoutManifest));

    final page = Completer<LibrarySnapshot>();
    fixture.catalog.pages.add(page.future);
    final returning = fixture.viewport.updateQuery(_gallery);
    expect(fixture.state.query, _album);
    expect(fixture.state.assets.single.previewPath, "album-old.jpg");
    final fresh = _page("gallery", preview: "gallery-repaired.jpg");
    page.complete(fresh);

    expect(await returning, isTrue);
    expect(fixture.state.query, _gallery);
    expect(fixture.state.assets.single, same(fresh.assets.single));
    expect(fixture.state.assets.single.previewPath, "gallery-repaired.jpg");
    expect(fixture.state.layoutManifest, same(initial.layoutManifest));
    expect(fixture.state.timeline, same(initial.timeline));
    expect(fixture.catalog.pageQueries, [_gallery]);
    expect(fixture.catalog.snapshotQueries, [_album]);
  });

  test(
    "returning from a later window loads fresh first-page details",
    () async {
      final initial = _projection("gallery", item: 3);
      final fixture = _Fixture(initial);
      addTearDown(fixture.dispose);
      fixture.state = fixture.state.copyWith(
        windowStartItemOffset: 3,
        activeTimeAnchor: LibraryTimeAnchor(
          revision: BigInt.one,
          queryId: "gallery",
          itemOffset: 3,
        ),
      );
      fixture.viewport.seed(fixture.state);
      final fresh = _page("gallery", preview: "gallery-first.jpg");
      fixture.catalog.pages.add(Future.value(fresh));

      expect(
        await fixture.viewport.updateQuery(_gallery, forceRefresh: true),
        isTrue,
      );
      expect(fixture.state.windowStartItemOffset, 0);
      expect(fixture.state.activeTimeAnchor, isNull);
      expect(fixture.state.assets.single.locationId, "gallery-0");
      expect(fixture.state.assets.single, same(fresh.assets.single));
      expect(fixture.state.layoutManifest, same(initial.layoutManifest));
      expect(fixture.state.timeline, same(initial.timeline));
      expect(fixture.catalog.pageQueries, [_gallery]);
      expect(fixture.catalog.snapshotQueries, isEmpty);
    },
  );

  for (final (identity, page) in [
    ("catalog", _page("gallery", catalogPath: "another.sqlite3")),
    ("revision", _page("gallery", revision: 2)),
    ("query", _page("another-query")),
  ]) {
    test("changed $identity requires a new coherent projection", () async {
      final initial = _projection("gallery");
      final fixture = _Fixture(initial);
      addTearDown(fixture.dispose);
      final coherent = _projection(
        "gallery",
        revision: 3,
        catalogPath: "current.sqlite3",
        preview: "coherent.jpg",
      );
      fixture.catalog.pages.add(Future.value(page));
      fixture.catalog.snapshots.add(Future.value(coherent));

      expect(
        await fixture.viewport.updateQuery(_gallery, forceRefresh: true),
        isTrue,
      );
      expect(fixture.state.catalogPath, "current.sqlite3");
      expect(fixture.state.catalogRevision, BigInt.from(3));
      expect(fixture.state.assets.single.previewPath, "coherent.jpg");
      expect(fixture.state.timeline, same(coherent.timeline));
      expect(fixture.state.layoutManifest, same(coherent.layoutManifest));
      expect(fixture.catalog.pageQueries, [_gallery]);
      expect(fixture.catalog.snapshotQueries, [_gallery]);
    });
  }

  test("an explicit anchor bypasses retained first-page geometry", () async {
    final fixture = _Fixture(_projection("gallery"));
    addTearDown(fixture.dispose);
    final anchored = _projection("gallery", item: 2, windowStart: 2);
    fixture.catalog.snapshots.add(Future.value(anchored));

    expect(
      await fixture.viewport.updateQuery(
        _gallery,
        anchorLocationId: "gallery-2",
        anchorAssetId: "asset-gallery-2",
        fallbackGlobalItemIndex: 2,
        forceRefresh: true,
      ),
      isTrue,
    );
    expect(fixture.state.windowStartItemOffset, 2);
    expect(fixture.state.assets.single.locationId, "gallery-2");
    expect(fixture.state.layoutManifest, same(anchored.layoutManifest));
    expect(fixture.catalog.pageQueries, isEmpty);
    expect(fixture.catalog.anchors.single?.requestedLocationId, "gallery-2");
    expect(fixture.catalog.anchors.single?.assetId, "asset-gallery-2");
  });

  for (final retainedRead in [true, false]) {
    test(
      "a superseded ${retainedRead ? 'page' : 'coherent'} read cannot publish or evict live layouts",
      () async {
        final initial = _projection("gallery");
        final fixture = _Fixture(initial);
        addTearDown(fixture.dispose);
        final oldPage = Completer<LibrarySnapshot>();
        final oldProjection = Completer<LibraryQuerySnapshot>();
        if (retainedRead) {
          fixture.catalog.pages.add(oldPage.future);
        } else {
          fixture.catalog.snapshots.add(oldProjection.future);
        }
        final old = fixture.viewport.updateQuery(
          retainedRead ? _gallery : _album,
          forceRefresh: true,
        );
        final favorites = _projection("favorites");
        fixture.catalog.snapshots.add(Future.value(favorites));
        expect(await fixture.viewport.updateQuery(_favorites), isTrue);
        expect(await old, isFalse);
        final published = fixture.state;

        if (retainedRead) {
          oldPage.complete(_page("gallery", revision: 2));
        } else {
          oldProjection.complete(_projection("album", revision: 2));
        }
        await Future<void>.delayed(Duration.zero);
        expect(fixture.state, same(published));
        final fresh = _page("gallery", preview: "current.jpg");
        fixture.catalog.pages.add(Future.value(fresh));
        expect(await fixture.viewport.updateQuery(_gallery), isTrue);
        expect(fixture.state.assets.single, same(fresh.assets.single));
        expect(fixture.state.layoutManifest, same(initial.layoutManifest));
        expect(
          fixture.catalog.snapshotQueries,
          retainedRead ? [_favorites] : [_album, _favorites],
        );
      },
    );
  }

  test(
    "a failed fresh page keeps the published result and supports retry",
    () async {
      final initial = _projection("gallery");
      final fixture = _Fixture(initial);
      addTearDown(fixture.dispose);
      fixture.catalog.pages.add(
        Future.error(
          const LibraryCatalogFailure(
            code: "read_failed",
            message: "Read failed",
          ),
        ),
      );
      expect(
        await fixture.viewport.updateQuery(_gallery, forceRefresh: true),
        isFalse,
      );
      expect(fixture.state.assets.single, same(initial.snapshot.assets.single));
      expect(fixture.state.layoutManifest, same(initial.layoutManifest));
      expect(fixture.state.queryActivity, isA<LibraryQueryFailed>());

      final fresh = _page("gallery", preview: "retry.jpg");
      fixture.catalog.pages.add(Future.value(fresh));
      expect(
        await fixture.viewport.updateQuery(_gallery, forceRefresh: true),
        isTrue,
      );
      expect(fixture.state.assets.single, same(fresh.assets.single));
      expect(fixture.state.queryActivity, isA<LibraryQueryIdle>());
      expect(fixture.catalog.snapshotQueries, isEmpty);
    },
  );

  test("a third query evicts the oldest of two retained layouts", () async {
    final initial = _projection("gallery");
    final fixture = _Fixture(initial);
    addTearDown(fixture.dispose);
    final album = _projection("album");
    fixture.catalog.snapshots.addAll([
      Future.value(album),
      Future.value(_projection("favorites")),
    ]);
    expect(await fixture.viewport.updateQuery(_album), isTrue);
    expect(await fixture.viewport.updateQuery(_favorites), isTrue);
    fixture.catalog.pages.add(Future.value(_page("album")));
    expect(await fixture.viewport.updateQuery(_album), isTrue);
    expect(fixture.state.layoutManifest, same(album.layoutManifest));

    final restored = _projection("gallery", preview: "reloaded.jpg");
    fixture.catalog.snapshots.add(Future.value(restored));
    expect(await fixture.viewport.updateQuery(_gallery), isTrue);
    expect(fixture.state.layoutManifest, same(restored.layoutManifest));
    expect(fixture.state.layoutManifest, isNot(same(initial.layoutManifest)));
    expect(fixture.catalog.pageQueries, [_album]);
    expect(fixture.catalog.snapshotQueries, [_album, _favorites, _gallery]);
  });

  test(
    "an over-budget layout is rejected without evicting a retained query",
    () {
      final cache = LibraryQueryProjectionCache();
      final gallery = _projection("gallery");
      final album = _projection("album");
      cache.retainSnapshot(_gallery, gallery);
      cache.retainSnapshot(
        _album,
        LibraryQuerySnapshot(
          snapshot: album.snapshot,
          timeline: LibraryTimeline(
            revision: BigInt.one,
            queryId: "album",
            totalItems: 4,
            buckets: List.filled(
              524289,
              const LibraryTimeBucket(itemCount: 0, aspectRatioSum: 0),
            )..[0] = const LibraryTimeBucket(itemCount: 4, aspectRatioSum: 5.5),
          ),
          layoutManifest: album.layoutManifest,
        ),
      );
      expect(cache.find(_album), isNull);
      expect(cache.find(_gallery)?.layout, same(gallery.layoutManifest));
      cache.clear();
    },
  );
}

class _Fixture {
  _Fixture(LibraryQuerySnapshot initial)
    : state = LibraryState.fromSnapshot(initial.snapshot).copyWith(
        timeline: initial.timeline,
        layoutManifest: initial.layoutManifest,
      ) {
    viewport = LibraryViewportController(
      catalog,
      () => state,
      (value) => state = value,
      () => false,
      (_) {},
    )..seed(state);
  }

  final catalog = _Catalog();
  LibraryState state;
  late final LibraryViewportController viewport;

  void dispose() => viewport.dispose();
}

LibraryQuerySnapshot _projection(
  String queryId, {
  int revision = 1,
  String catalogPath = "fixture.sqlite3",
  String? preview,
  int item = 0,
  int? windowStart,
}) {
  final catalogRevision = BigInt.from(revision);
  final builder =
      LibraryGalleryLayoutManifestBuilder(
        revision: catalogRevision,
        queryId: queryId,
        totalItems: 4,
      )..append(
        LibraryGalleryLayoutManifestChunk(
          revision: catalogRevision,
          queryId: queryId,
          totalItems: 4,
          startOrdinal: 0,
          locationIds: [
            for (var index = 0; index < 4; index++) "$queryId-$index",
          ],
          aspectRatioMilli: Uint16List.fromList([1000, 1200, 1500, 1800]),
          dateGroupIndices: Uint16List(4),
          dateGroups: const ["2026-12-01"],
          flags: Uint8List.fromList(
            List.filled(4, libraryGalleryLayoutDimensionsKnownFlag),
          ),
        ),
      );
  return LibraryQuerySnapshot(
    snapshot: _page(
      queryId,
      revision: revision,
      catalogPath: catalogPath,
      preview: preview,
      item: item,
      windowStart: windowStart,
    ),
    timeline: LibraryTimeline(
      revision: catalogRevision,
      queryId: queryId,
      totalItems: 4,
      buckets: const [LibraryTimeBucket(itemCount: 4, aspectRatioSum: 5.5)],
    ),
    layoutManifest: builder.build(),
  );
}

LibrarySnapshot _page(
  String queryId, {
  int revision = 1,
  String catalogPath = "fixture.sqlite3",
  String? preview,
  int item = 0,
  int? windowStart,
}) {
  final location = "$queryId-$item";
  return LibrarySnapshot(
    catalogPath: catalogPath,
    revision: BigInt.from(revision),
    queryId: queryId,
    roots: const [
      LibraryRoot(
        id: "root",
        path: "fixture",
        displayPath: "fixture",
        createdUnixMs: 1,
        assetCount: 4,
        issueCount: 0,
        activeScanId: "scan",
        availability: LibraryRootAvailability.available,
      ),
    ],
    assets: [
      LibraryAsset(
        assetId: "asset-$location",
        locationId: location,
        rootId: "root",
        activeScanId: "scan",
        sourcePath: "$location.png",
        displayPath: "$location.png",
        relativePath: "$location.png",
        previewPath: preview ?? "$queryId-old.jpg",
        fileSize: BigInt.one,
        modifiedUnixMs: 1,
        sourceRevision: null,
        sourceGeneration: BigInt.one,
        width: const [1000, 1200, 1500, 1800][item],
        height: 1000,
      ),
    ],
    queryAnchorResolution: windowStart == null
        ? null
        : LibraryQueryAnchorResolution(
            requestedLocationId: location,
            locationId: location,
            ordinal: item,
            windowStartItemOffset: windowStart,
          ),
  );
}

class _Catalog implements LibraryCatalog {
  final pages = Queue<Future<LibrarySnapshot>>();
  final snapshots = Queue<Future<LibraryQuerySnapshot>>();
  final pageQueries = <LibraryGalleryQuery>[];
  final snapshotQueries = <LibraryGalleryQuery>[];
  final anchors = <LibraryQueryAnchor?>[];

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) {
    expect(after, isNull);
    expect(before, isNull);
    pageQueries.add(query);
    return pages.removeFirst();
  }

  @override
  Future<LibraryQuerySnapshot> loadQuerySnapshot({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
  }) {
    snapshotQueries.add(query);
    anchors.add(anchor);
    return snapshots.removeFirst();
  }

  @override
  Future<LibraryTimeSnapshot> resolveTimeIntent({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeIntent intent,
  }) => throw StateError("Unexpected time navigation");

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) =>
      throw StateError("Timeline must come from a coherent snapshot");

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) => throw StateError("Unexpected time navigation");

  @override
  Future<bool> unregisterRoot(String rootId) =>
      throw StateError("Unexpected root removal");
}
