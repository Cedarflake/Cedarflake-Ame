import "dart:async";

import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/domain/library_query_snapshot.dart";
import "package:cedarflake_ame/features/library/domain/library_time_snapshot.dart";
import "package:cedarflake_ame/features/library/application/library_viewport_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_gallery_query_transition.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_wall.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  for (final previous in [true, false]) {
    final direction = previous ? "previous" : "next";
    test("stale $direction page retains the middle gallery identity", () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final loading = fixture.loadPage(previous);
      fixture.catalog.page.completeError(_staleCursor);
      await loading;

      expect(fixture.catalog.anchors.single?.requestedLocationId, "middle");
      expect(fixture.catalog.anchors.single?.assetId, "asset-middle");
      expect(fixture.catalog.anchors.single?.fallbackGlobalItemIndex, 4101);
      expect(fixture.state.windowStartItemOffset, 4200);
      final position = fixture.publications.single.position!;
      expect(position.locationId, "middle");
      expect(position.globalItemIndex, 4201);
      expect(position.itemFraction, 0.3);
      expect(position.viewportFraction, 0.5);
      expect(fixture.state.isLoadingPage, isFalse);
      expect(fixture.state.isLoadingPreviousPage, isFalse);
    });

    test("a seek and a stale $direction cursor release each other", () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      Future<bool> seek() => fixture.viewport.jumpToTime(
        fixture.state.timeline!.buckets.first,
        itemOffset: 57,
      );
      // Both orders happen before the timeline's first scheduled read.
      final early = previous ? seek() : null;
      final loading = fixture.loadPage(previous);
      final navigation = early ?? seek();
      await Future<void>.delayed(Duration.zero);
      expect(fixture.catalog.pageReads, 1);
      expect(fixture.catalog.timeReads, 0);

      fixture.catalog.page.completeError(_staleCursor);
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state.isLoadingPage, isFalse);
      expect(fixture.state.isLoadingPreviousPage, isFalse);
      await loading;
      expect(await navigation, isTrue);
      expect(fixture.state.activeTimeAnchor?.itemOffset, 57);
      expect(fixture.state.catalogRevision, BigInt.two);
      expect(fixture.catalog.anchors, isEmpty);
    });

    test("a failed $direction edge waits for an explicit retry", () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      void showEdge() => fixture.viewport.ensureVisibleRange(
        startItemOffset: previous ? 4099 : 4101,
        endItemOffsetExclusive: previous ? 4102 : 4104,
      );
      showEdge();
      await Future<void>.delayed(Duration.zero);
      showEdge();
      fixture.catalog.page.completeError(
        const LibraryCatalogFailure(code: "read_failed", message: "offline"),
      );
      await Future<void>.delayed(Duration.zero);
      showEdge();
      expect(fixture.state.isLoadingVisibleRange, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(fixture.catalog.pageReads, 1);
      final failed = fixture.state;
      expect(
        previous ? failed.previousPageErrorMessage : failed.pageErrorMessage,
        contains("offline"),
      );
      fixture.catalog.page = Completer<LibrarySnapshot>();
      final retry = fixture.loadPage(previous);
      expect(fixture.catalog.pageReads, 2);
      fixture.catalog.page.complete(_snapshot(1));
      await retry;
      expect(fixture.state.previousPageErrorMessage, isNull);
      expect(fixture.state.pageErrorMessage, isNull);
    });
  }

  test("a failed distant read is not reissued by layout at rest", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    fixture.catalog.timeFailure = const LibraryCatalogFailure(
      code: "read_failed",
      message: "unavailable",
    );
    void visit(int offset) => fixture.viewport.ensureVisibleRange(
      startItemOffset: offset,
      endItemOffsetExclusive: offset + 2,
    );
    visit(18);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.state.timeNavigationErrorMessage, contains("unavailable"));
    visit(18);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.state.isLoadingVisibleRange, isFalse);
    expect(fixture.catalog.timeReads, 1);
    visit(24);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.catalog.timeReads, 2);
    fixture.catalog.timeFailure = null;
    expect(
      await fixture.viewport.jumpToTime(
        fixture.state.timeline!.buckets.first,
        itemOffset: 24,
      ),
      isTrue,
    );
    expect(fixture.state.timeNavigationErrorMessage, isNull);
    expect(fixture.state.windowStartItemOffset, 24);
  });

  test(
    "a date seek releases a stale page waiting behind a committed refresh",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final old = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = old;
      final commit = fixture.viewport.refreshCurrentQuery();
      await fixture.catalog.refreshStarted.future;
      final page = fixture.loadPage(false);
      fixture.catalog.page.completeError(_staleCursor);
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state.isLoadingPage, isTrue);

      final seek = fixture.viewport.jumpToTime(
        fixture.state.timeline!.buckets.first,
        itemOffset: 57,
      );
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state.isLoadingPage, isFalse);
      await page;
      expect(await seek, isTrue);
      expect(await commit, isTrue);
      expect(fixture.catalog.timeReads, 1);
      expect(fixture.catalog.anchors, hasLength(2));
      final published = fixture.state;
      old.completeError(StateError("retired refresh"));
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state, same(published));
      expect(fixture.state.catalogRevision, BigInt.two);
    },
  );

  test(
    "a date from a departing timeline cannot retire an admitted search",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final timeline = fixture.state.timeline!;
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      const query = LibraryGalleryQuery(searchText: "new scope");
      final search = fixture.viewport.updateQuery(query);
      await fixture.catalog.refreshStarted.future;
      final jump = fixture.viewport.jumpToTime(timeline.buckets.first);
      pending.complete(_querySnapshot(null));
      expect(await search, isTrue);
      expect(await jump, isFalse);
      expect(fixture.state.query, query);
      expect(fixture.state.isLoadingTimeAnchor, isFalse);
      expect(fixture.catalog.timeReads, 0);
    },
  );

  test(
    "repeatedly overtaken commits stay bounded and service the latest query",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final reads = <Completer<void>>[];
      fixture.catalog.holdAnchoredReads = reads;
      final commit = fixture.viewport.refreshCurrentQuery();
      await fixture.catalog.refreshStarted.future;
      for (var i = 0; i < 12; i++) {
        final query = LibraryGalleryQuery(searchText: "draft $i");
        expect(await fixture.viewport.updateQuery(query), isTrue);
        await Future<void>.delayed(Duration.zero);
      }
      expect(reads, hasLength(2));
      reads.first.complete();
      await Future<void>.delayed(Duration.zero);
      expect(reads, hasLength(3));
      reads.last.complete();
      expect(await commit, isTrue);
      expect(fixture.state.query.searchText, "draft 11");
      final finalPage = fixture.state;
      reads[1].completeError(StateError("retired read"));
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state, same(finalPage));
    },
  );

  test(
    "retired windows cap physical pages without blocking the latest edge",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final pages = <Future<void>>[];
      for (var i = 0; i < 12; i++) {
        pages.add(fixture.loadPage(false));
        if (i < 11) fixture.viewport.supersedeExternalRequests();
      }
      expect(fixture.catalog.pageReads, 2);
      fixture.catalog.page.complete(_snapshot(1));
      await Future.wait(pages);
      expect(fixture.catalog.pageReads, 3);
      expect(fixture.state.isLoadingPage, isFalse);
      expect(fixture.state.pageErrorMessage, isNull);
    },
  );

  test(
    "retiring a draft preserves failed edge feedback and retry ownership",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final page = fixture.loadPage(false);
      fixture.catalog.page.completeError(StateError("offline"));
      await page;
      expect(fixture.state.pageErrorMessage, contains("offline"));
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      final draft = fixture.viewport.updateQuery(
        const LibraryGalleryQuery(searchText: "draft"),
      );
      await fixture.catalog.refreshStarted.future;
      fixture.viewport.supersedeExternalRequests();
      expect(await draft, isFalse);
      pending.completeError(StateError("retired query"));
      fixture.viewport.ensureVisibleRange(
        startItemOffset: 4101,
        endItemOffsetExclusive: 4104,
      );
      await Future<void>.delayed(Duration.zero);
      expect(fixture.catalog.pageReads, 1);
      expect(fixture.state.pageErrorMessage, contains("offline"));
      expect(fixture.state.isRefreshingQuery, isFalse);
    },
  );

  test("a disjoint passive range cannot revoke a committed import", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    final pending = Completer<LibraryQuerySnapshot>();
    fixture.catalog.firstRefresh = pending;
    final commit = fixture.viewport.refreshPrimaryScanCatalog();
    await fixture.catalog.refreshStarted.future;
    fixture.viewport.ensureVisibleRange(
      startItemOffset: 26,
      endItemOffsetExclusive: 38,
    );
    await Future<void>.delayed(Duration.zero);
    expect(fixture.catalog.timeReads, 0);
    pending.complete(_querySnapshot(fixture.catalog.anchors.single));
    expect(await commit, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.state.catalogRevision, BigInt.two);
    expect(fixture.state.isLoadingVisibleRange, isFalse);
    expect(fixture.publications.single.position?.locationId, "middle");
  });

  test("pages started during a committed read retire on publication", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    final pending = Completer<LibraryQuerySnapshot>();
    fixture.catalog.firstRefresh = pending;
    final commit = fixture.viewport.refreshCurrentQuery();
    await fixture.catalog.refreshStarted.future;
    final loading = fixture.loadPage(false);
    expect(fixture.catalog.pageReads, 1);
    pending.complete(_querySnapshot(fixture.catalog.anchors.single));
    expect(await commit, isTrue);
    fixture.catalog.page.completeError(StateError("retired cursor"));
    await loading;
    expect(fixture.state.catalogRevision, BigInt.two);
    expect(fixture.state.pageErrorMessage, isNull);
    expect(fixture.state.isLoadingPage, isFalse);
  });

  test(
    "page recovery waits for scrolling and captures its final position",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      fixture.transition.setUserScrolling(true);
      fixture.viewport.queryProjections.invalidatePosition();
      final loading = fixture.loadPage(true);
      fixture.catalog.page.completeError(_staleCursor);
      await Future<void>.delayed(Duration.zero);
      expect(fixture.catalog.anchors, isEmpty);
      fixture.moveToAfter();
      fixture.transition.setUserScrolling(false);
      await loading;
      expect(fixture.catalog.anchors.single?.requestedLocationId, "after");
      expect(fixture.publications.single.position?.globalItemIndex, 4202);
    },
  );

  test("later scrolling retires an in-flight recovery anchor", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    final pending = Completer<LibraryQuerySnapshot>();
    fixture.catalog.firstRefresh = pending;
    final loading = fixture.loadPage(true);
    fixture.catalog.page.completeError(_staleCursor);
    await fixture.catalog.refreshStarted.future;
    final oldAnchor = fixture.catalog.anchors.single;
    fixture.transition.setUserScrolling(true);
    fixture.viewport.queryProjections.invalidatePosition();
    fixture.moveToAfter();
    pending.complete(_querySnapshot(oldAnchor));
    await Future<void>.delayed(Duration.zero);
    expect(fixture.state.catalogRevision, BigInt.one);
    expect(fixture.publications, isEmpty);
    fixture.transition.setUserScrolling(false);
    await loading;
    expect(
      fixture.catalog.anchors.map((anchor) => anchor?.requestedLocationId),
      ["middle", "after"],
    );
    expect(fixture.publications.single.position?.globalItemIndex, 4202);
    expect(fixture.state.isLoadingPreviousPage, isFalse);
  });

  test(
    "disposal releases a pending recovery without accepting its late read",
    () async {
      final fixture = _Fixture();
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      final loading = fixture.loadPage(true);
      fixture.catalog.page.completeError(_staleCursor);
      await fixture.catalog.refreshStarted.future;
      fixture.dispose();
      await loading;
      pending.complete(_querySnapshot(fixture.catalog.anchors.single));
      await Future<void>.delayed(Duration.zero);
      expect(fixture.state.catalogRevision, BigInt.one);
      expect(fixture.publications, isEmpty);
    },
  );

  test("retired page cannot replace a newer query", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    final loading = fixture.loadPage(true);
    fixture.viewport.supersedeExternalRequests();
    fixture.state = fixture.state.copyWith(queryId: "replacement");
    fixture.catalog.page.completeError(_staleCursor);
    await loading;
    expect(fixture.state.queryId, "replacement");
    expect(fixture.catalog.anchors, isEmpty);
    expect(fixture.publications, isEmpty);
    expect(fixture.state.isLoadingPreviousPage, isFalse);
  });

  test("page recovery cannot erase a newer query failure", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    final pending = Completer<LibraryQuerySnapshot>();
    fixture.catalog.firstRefresh = pending;
    final loading = fixture.loadPage(true);
    fixture.catalog.page.completeError(_staleCursor);
    await fixture.catalog.refreshStarted.future;
    final recoveryAnchor = fixture.catalog.anchors.single;

    final applied = await fixture.viewport.updateQuery(
      const LibraryGalleryQuery(searchText: "unavailable"),
    );
    expect(applied, isFalse);
    final queryFailure = fixture.state.queryActivity;
    expect(queryFailure, isA<LibraryQueryFailed>());

    pending.complete(_querySnapshot(recoveryAnchor));
    await loading;
    expect(fixture.state.queryActivity, same(queryFailure));
    expect(fixture.state.windowStartItemOffset, 4100);
    expect(fixture.catalog.anchors, hasLength(2));
    expect(fixture.publications, isEmpty);
    expect(fixture.state.isLoadingPreviousPage, isFalse);
  });

  test(
    "passive refresh captures the mounted gallery after admission",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final retained = fixture.state;
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      final refresh = fixture.viewport.refreshFromSynchronization(
        catalogRevision: BigInt.two,
      );
      await fixture.catalog.refreshStarted.future;
      expect(fixture.state.isLoadingTimeline, isFalse);
      expect(fixture.state.isRefreshingQuery, isFalse);
      expect(fixture.state.timeline, same(retained.timeline));
      expect(fixture.state.assets, same(retained.assets));
      pending.complete(_querySnapshot(fixture.catalog.anchors.single));
      expect(await refresh, LibraryQueryUpdateOutcome.applied);
      expect(fixture.catalog.anchors.single?.requestedLocationId, "middle");
      expect(fixture.publications.single.position?.globalItemIndex, 4201);
    },
  );

  test(
    "a page requested during synchronization keeps its read and recovery",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      final refresh = fixture.viewport.refreshFromSynchronization(
        catalogRevision: BigInt.two,
      );
      await fixture.catalog.refreshStarted.future;
      final loading = fixture.loadPage(true);
      expect(fixture.state.isLoadingPreviousPage, isTrue);
      pending.complete(_querySnapshot(fixture.catalog.anchors.single));
      expect(await refresh, LibraryQueryUpdateOutcome.superseded);
      expect(fixture.state.isLoadingPreviousPage, isTrue);
      expect(fixture.state.catalogRevision, BigInt.one);
      fixture.moveToAfter();
      fixture.catalog.page.completeError(_staleCursor);
      await loading;
      expect(fixture.publications.single.position?.locationId, "after");
      expect(fixture.state.catalogRevision, BigInt.two);
      expect(fixture.state.isLoadingPreviousPage, isFalse);
    },
  );

  test("supersession retires a gesture-delayed passive refresh", () async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    fixture.transition.setUserScrolling(true);
    fixture.viewport.queryProjections.invalidatePosition();
    final passive = fixture.viewport.refreshFromSynchronization(
      catalogRevision: BigInt.two,
    );
    await Future<void>.delayed(Duration.zero);
    fixture.viewport.supersedeExternalRequests();
    fixture.transition.setUserScrolling(false);
    expect(await passive, LibraryQueryUpdateOutcome.superseded);
    expect(fixture.catalog.anchors, isEmpty);
    expect(fixture.publications, isEmpty);
    expect(fixture.state.catalogRevision, BigInt.one);
  });

  test(
    "busy passive refresh cannot retire the page recovery position",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final pending = Completer<LibraryQuerySnapshot>();
      fixture.catalog.firstRefresh = pending;
      final loading = fixture.loadPage(true);
      fixture.catalog.page.completeError(_staleCursor);
      await fixture.catalog.refreshStarted.future;

      final passive = await fixture.viewport.refreshFromSynchronization(
        catalogRevision: BigInt.two,
      );
      expect(passive, LibraryQueryUpdateOutcome.busy);
      expect(fixture.catalog.anchors, hasLength(1));
      pending.complete(_querySnapshot(fixture.catalog.anchors.single));
      await loading;
      final position = fixture.publications.single.position!;
      expect(position.locationId, "middle");
      expect(position.itemFraction, 0.3);
      expect(position.viewportFraction, 0.5);
    },
  );

  test(
    "ordinary page failure preserves the window and reports the error",
    () async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final loading = fixture.loadPage(true);
      fixture.catalog.page.completeError(
        const LibraryCatalogFailure(
          code: "read_failed",
          message: "read failed",
        ),
      );
      await loading;
      expect(fixture.state.windowStartItemOffset, 4100);
      expect(fixture.state.previousPageErrorMessage, contains("read failed"));
      expect(fixture.catalog.anchors, isEmpty);
      expect(fixture.publications, isEmpty);
      expect(fixture.state.isLoadingPreviousPage, isFalse);
    },
  );
}

const _staleCursor = LibraryCatalogFailure(
  code: "catalog_cursor_stale",
  message: "Preview metadata changed the catalog revision",
);

class _Fixture {
  _Fixture() {
    viewport = LibraryViewportController(
      catalog,
      () => state,
      (value) => state = value,
      () => false,
      (_) {},
    )..seed(state);
    transition = LibraryGalleryQueryTransition(
      readState: () => state,
      capturePosition: (_) => position,
      readViewerAnchor: () => null,
      reconcileViewer: () async {},
      onPublished: publications.add,
      onFailed: () {},
    );
    viewport.queryProjections.attach(transition);
  }

  final catalog = _Catalog();
  LibraryState state = LibraryState.fromSnapshot(
    _snapshot(1),
  ).copyWith(windowStartItemOffset: 4100, timeline: _timeline(1));
  LibraryGalleryVisiblePosition position = LibraryGalleryVisiblePosition(
    queryId: "query",
    revision: BigInt.one,
    monthKey: "2012-05",
    locationId: "middle",
    assetId: "asset-middle",
    globalItemIndex: 4101,
    itemFraction: 0.3,
    viewportFraction: 0.5,
  );
  final publications = <LibraryGalleryQueryPublication>[];
  late final LibraryViewportController viewport;
  late final LibraryGalleryQueryTransition transition;

  Future<void> loadPage(bool previous) async {
    if (previous) {
      await viewport.loadPreviousPage();
    } else {
      await viewport.loadNextPage();
    }
  }

  void moveToAfter() {
    position = LibraryGalleryVisiblePosition(
      queryId: "query",
      revision: BigInt.one,
      monthKey: "2012-05",
      locationId: "after",
      assetId: "asset-after",
      globalItemIndex: 4102,
      itemFraction: 0.3,
      viewportFraction: 0.5,
    );
  }

  void dispose() {
    transition.dispose();
    viewport.dispose();
  }
}

class _Catalog implements LibraryCatalog {
  var page = Completer<LibrarySnapshot>();
  int pageReads = 0;
  int timeReads = 0;
  LibraryCatalogFailure? timeFailure;
  final anchors = <LibraryQueryAnchor?>[];
  final refreshStarted = Completer<void>();
  Completer<LibraryQuerySnapshot>? firstRefresh;
  List<Completer<void>>? holdAnchoredReads;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) {
    pageReads++;
    return page.future;
  }

  @override
  Future<LibraryQuerySnapshot> loadQuerySnapshot({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
  }) async {
    anchors.add(anchor);
    if (query.searchText == "unavailable") {
      throw const LibraryCatalogFailure(
        code: "read_failed",
        message: "Search snapshot unavailable",
      );
    }
    if (!refreshStarted.isCompleted) {
      refreshStarted.complete();
    }
    if (anchor != null && holdAnchoredReads != null) {
      final gate = Completer<void>();
      holdAnchoredReads!.add(gate);
      await gate.future;
    }
    if (anchors.length == 1 && firstRefresh != null) {
      return firstRefresh!.future;
    }
    return _querySnapshot(anchor);
  }

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async =>
      _timeline(2);

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) async {
    timeReads++;
    throw timeFailure ?? _staleCursor;
  }

  @override
  Future<LibraryTimeSnapshot> resolveTimeIntent({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeIntent intent,
  }) async {
    final timeline = _timeline(2);
    return LibraryTimeSnapshot(
      snapshot: _snapshot(2),
      timeline: timeline,
      anchor: LibraryTimeAnchor(
        revision: timeline.revision,
        queryId: timeline.queryId,
        monthKey: intent.monthKey,
        itemOffset: intent.itemOffset,
      ),
      windowStartItemOffset: intent.itemOffset,
    );
  }

  @override
  Future<bool> unregisterRoot(String rootId) =>
      throw UnimplementedError("This fixture does not remove roots");
}

LibraryQuerySnapshot _querySnapshot(LibraryQueryAnchor? anchor) =>
    LibraryQuerySnapshot(
      snapshot: _snapshot(2, anchor: anchor),
      timeline: _timeline(2),
    );

LibrarySnapshot _snapshot(int revision, {LibraryQueryAnchor? anchor}) {
  final cursor = LibraryCatalogCursor(
    revision: BigInt.from(revision),
    queryId: "query",
    primaryMissing: false,
    primaryText: "2012-05",
    primaryNumber: 1,
    rootId: "fixture-root",
    locationId: "middle",
  );
  return LibrarySnapshot(
    catalogPath: "fixture.sqlite3",
    revision: BigInt.from(revision),
    queryId: "query",
    roots: const [
      LibraryRoot(
        id: "fixture-root",
        path: "fixture",
        displayPath: "fixture",
        activeScanId: "scan",
        createdUnixMs: 1,
        assetCount: 10000,
        issueCount: 0,
      ),
    ],
    assets: [_asset("before"), _asset("middle"), _asset("after")],
    previousCursor: cursor,
    nextCursor: cursor,
    queryAnchorResolution: anchor == null
        ? null
        : LibraryQueryAnchorResolution(
            requestedLocationId: anchor.requestedLocationId,
            locationId: anchor.requestedLocationId,
            ordinal: anchor.requestedLocationId == "after" ? 4202 : 4201,
            windowStartItemOffset: 4200,
          ),
  );
}

LibraryTimeline _timeline(int revision) => LibraryTimeline(
  revision: BigInt.from(revision),
  queryId: "query",
  totalItems: 10000,
  buckets: const [
    LibraryTimeBucket(
      monthKey: "2026-09",
      itemCount: 4000,
      aspectRatioSum: 4000,
    ),
    LibraryTimeBucket(
      monthKey: "2012-05",
      itemCount: 6000,
      aspectRatioSum: 6000,
    ),
  ],
);

LibraryAsset _asset(String id) => LibraryAsset(
  assetId: "asset-$id",
  locationId: id,
  rootId: "fixture-root",
  activeScanId: "scan",
  sourcePath: "$id.png",
  displayPath: "$id.png",
  relativePath: "$id.png",
  previewPath: "$id.preview.png",
  fileSize: BigInt.one,
  modifiedUnixMs: 1,
  sourceRevision: null,
  sourceGeneration: BigInt.one,
  width: 800,
  height: 600,
);
