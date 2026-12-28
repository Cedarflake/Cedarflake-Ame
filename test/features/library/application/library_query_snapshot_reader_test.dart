import "dart:async";

import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/domain/library_query_snapshot.dart";
import "package:cedarflake_ame/features/library/domain/library_time_snapshot.dart";
import "package:cedarflake_ame/features/library/application/library_query_snapshot_reader.dart";
import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_viewport_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/fixed_query_projection.dart";

void main() {
  test(
    "a superseded queue read cannot publish its older organization counts",
    () async {
      const olderCounts = LibraryOrganizationCounts(
        total: 1,
        pending: 0,
        deferred: 1,
        organized: 0,
        ignored: 0,
      );
      const currentCounts = LibraryOrganizationCounts(
        total: 1,
        pending: 0,
        deferred: 0,
        organized: 0,
        ignored: 1,
      );
      final pending = Completer<LibraryQuerySnapshot>();
      final current = _querySnapshot(8, queryId: "deferred");
      final reader = LibraryQuerySnapshotReader(
        _AtomicCatalog([
          pending.future,
          Future.value(
            LibraryQuerySnapshot(
              snapshot: current.snapshot,
              timeline: current.timeline,
              organizationCounts: currentCounts,
            ),
          ),
        ]),
      );
      var generation = 1;
      final oldRead = reader.loadCurrent(
        query: const LibraryGalleryQuery(
          organizationQueue: LibraryOrganizationQueue.pending,
        ),
        anchor: null,
        canPublish: () => generation == 1,
      );
      expect(libraryForegroundReads.isBusy, isTrue);
      generation = 2;
      final newRead = await reader.loadCurrent(
        query: const LibraryGalleryQuery(
          organizationQueue: LibraryOrganizationQueue.deferred,
        ),
        anchor: null,
        canPublish: () => generation == 2,
      );
      expect(libraryForegroundReads.isBusy, isTrue);
      final previous = _querySnapshot(7, queryId: "pending");
      pending.complete(
        LibraryQuerySnapshot(
          snapshot: previous.snapshot,
          timeline: previous.timeline,
          organizationCounts: olderCounts,
        ),
      );
      expect(newRead?.organizationCounts, same(currentCounts));
      expect(await oldRead, isNull);
      expect(libraryForegroundReads.isBusy, isFalse);
    },
  );

  test(
    "later input rejects the obsolete anchored page before publication",
    () async {
      final pending = Completer<LibraryQuerySnapshot>();
      final catalog = _AtomicCatalog([pending.future]);
      var state = LibraryState.fromSnapshot(_querySnapshot(1).snapshot);
      final controller = LibraryViewportController(
        catalog,
        () => state,
        (value) => state = value,
        () => false,
        (_) {},
      );
      addTearDown(controller.dispose);
      controller.seed(state);
      controller.queryProjections.attach(
        const FixedQueryProjection(
          LibraryQueryAnchor(
            requestedLocationId: "old-position",
            fallbackGlobalItemIndex: 12,
          ),
        ),
      );
      final read = controller.refreshFromSynchronization(
        catalogRevision: BigInt.two,
      );
      expect(catalog.requests.single?.requestedLocationId, "old-position");
      controller.queryProjections.invalidatePosition();
      pending.complete(_querySnapshot(2));
      expect(await read, LibraryQueryUpdateOutcome.superseded);
      expect(catalog.foregroundAtRead.single, isFalse);
      expect(state.catalogRevision, BigInt.one);
    },
  );

  test(
    "query replacement consumes one coherent snapshot during catalog updates",
    () async {
      final catalog = _AtomicCatalog([Future.value(_querySnapshot(8))]);
      var state = LibraryState.fromSnapshot(_querySnapshot(7).snapshot);
      final controller = LibraryViewportController(
        catalog,
        () => state,
        (value) => state = value,
        () => false,
        (_) {},
      );
      addTearDown(controller.dispose);
      controller.seed(state);

      controller.queryProjections.attach(
        const FixedQueryProjection(
          LibraryQueryAnchor(
            requestedLocationId: "old-location",
            assetId: "asset",
            fallbackGlobalItemIndex: 19,
          ),
        ),
      );
      expect(
        await controller.refreshFromSynchronization(
          catalogRevision: BigInt.from(8),
        ),
        LibraryQueryUpdateOutcome.applied,
      );
      expect(state.catalogRevision, BigInt.from(8));
      expect(state.timeline?.revision, BigInt.from(8));
      expect(catalog.requests, hasLength(1));
      expect(catalog.requests.single?.requestedLocationId, "old-location");
      expect(catalog.requests.single?.assetId, "asset");
      expect(catalog.requests.single?.fallbackGlobalItemIndex, 19);
      expect(catalog.separateReads, 0);
    },
  );

  test(
    "first page refresh does not assemble independent page and timeline reads",
    () async {
      final catalog = _AtomicCatalog([Future.value(_querySnapshot(9))]);
      var state = LibraryState.fromSnapshot(_querySnapshot(7).snapshot);
      final controller = LibraryViewportController(
        catalog,
        () => state,
        (value) => state = value,
        () => false,
        (_) {},
      );
      addTearDown(controller.dispose);
      controller.seed(state);
      expect(await controller.refreshCurrentQuery(), isTrue);
      expect(catalog.foregroundAtRead.single, isFalse);
      expect(state.catalogRevision, BigInt.from(9));
      expect(state.timeline?.revision, BigInt.from(9));
      expect(catalog.separateReads, 0);
    },
  );

  test("anchored committed reload retains its nonzero window offset", () async {
    const resolution = LibraryQueryAnchorResolution(
      requestedLocationId: "kept",
      locationId: "kept",
      ordinal: 1224,
      windowStartItemOffset: 1000,
    );
    final result = LibraryQuerySnapshot(
      snapshot: LibrarySnapshot(
        catalogPath: "fixture.sqlite3",
        revision: BigInt.two,
        queryId: "query",
        roots: const [],
        assets: const [],
        queryAnchorResolution: resolution,
      ),
      timeline: LibraryTimeline(
        revision: BigInt.two,
        queryId: "query",
        totalItems: 2000,
        buckets: const [
          LibraryTimeBucket(itemCount: 2000, aspectRatioSum: 2000),
        ],
      ),
    );
    final catalog = _AtomicCatalog([Future.value(result)]);
    var state = LibraryState.fromSnapshot(_querySnapshot(1).snapshot);
    final controller = LibraryViewportController(
      catalog,
      () => state,
      (value) => state = value,
      () => false,
      (_) {},
    );
    addTearDown(controller.dispose);
    controller.seed(state);
    controller.queryProjections.attach(
      const FixedQueryProjection(
        LibraryQueryAnchor(
          requestedLocationId: "kept",
          assetId: "asset",
          fallbackGlobalItemIndex: 724,
        ),
      ),
    );
    expect(await controller.refreshCurrentQuery(), isTrue);
    expect(state.windowStartItemOffset, 1000);
    expect(state.queryAnchorResolution, same(resolution));
    expect(state.timeline?.totalItems, 2000);
    expect(catalog.requests.single?.assetId, "asset");
    expect(catalog.separateReads, 0);
  });

  test(
    "a superseded coherent response cannot overwrite a newer query",
    () async {
      final oldResult = Completer<LibraryQuerySnapshot>();
      final catalog = _AtomicCatalog([
        oldResult.future,
        Future.value(_querySnapshot(9, queryId: "new")),
      ]);
      var state = LibraryState.fromSnapshot(_querySnapshot(7).snapshot);
      final controller = LibraryViewportController(
        catalog,
        () => state,
        (value) => state = value,
        () => false,
        (_) {},
      );
      addTearDown(controller.dispose);
      controller.seed(state);
      final old = controller.updateQuery(
        const LibraryGalleryQuery(searchText: "old"),
      );
      expect(catalog.foregroundAtRead.single, isTrue);
      expect(
        await controller.updateQuery(
          const LibraryGalleryQuery(searchText: "new"),
        ),
        isTrue,
      );
      oldResult.complete(_querySnapshot(8, queryId: "old"));
      expect(await old, isFalse);
      expect(state.query.searchText, "new");
      expect(state.catalogRevision, BigInt.from(9));
    },
  );

  test(
    "rapid search bounds physical reads and keeps only the last queued query",
    () async {
      final first = Completer<LibraryQuerySnapshot>();
      final second = Completer<LibraryQuerySnapshot>();
      final catalog = _AtomicCatalog([
        first.future,
        second.future,
        Future.value(_querySnapshot(9, queryId: "final")),
      ]);
      var state = LibraryState.fromSnapshot(_querySnapshot(7).snapshot);
      final controller = LibraryViewportController(
        catalog,
        () => state,
        (value) => state = value,
        () => false,
        (_) {},
      )..seed(state);
      addTearDown(controller.dispose);

      final updates = [
        for (var i = 0; i < 20; i++)
          controller.updateQuery(LibraryGalleryQuery(searchText: "result $i")),
      ];
      expect(catalog.queries, ["result 0", "result 1"]);
      expect(await Future.wait(updates.take(19)), everyElement(isFalse));
      expect(state.isRefreshingQuery, isTrue);
      first.completeError(StateError("retired"));
      expect(await updates.last, isTrue);
      expect(catalog.queries, ["result 0", "result 1", "result 19"]);
      second.complete(_querySnapshot(8, queryId: "old"));
      await Future<void>.delayed(Duration.zero);
      expect(state.query.searchText, "result 19");
      expect(state.queryId, "final");
      expect(state.queryActivity, isA<LibraryQueryIdle>());
      expect(libraryForegroundReads.isBusy, isFalse);
    },
  );

  test("removal refresh publishes one coherent projection", () async {
    final pending = Completer<LibraryQuerySnapshot>();
    final catalog = _AtomicCatalog([pending.future]);
    final initial = LibraryState.fromSnapshot(_querySnapshot(7).snapshot);
    var state = initial;
    final controller = LibraryViewportController(
      catalog,
      () => state,
      (value) => state = value,
      () => false,
      (_) {},
    );
    addTearDown(controller.dispose);
    controller.seed(state);
    final read = controller.reloadCommittedRootRemovalFirstPage(
      removedRootId: "removed",
    );
    expect(state, same(initial));
    pending.complete(_querySnapshot(8));
    expect(await read, isTrue);
    expect(state.catalogRevision, BigInt.from(8));
    expect(state.timeline?.revision, BigInt.from(8));
    expect(state.isLoadingTimeline, isFalse);
    expect(catalog.separateReads, 0);
  });

  test(
    "rejects inconsistent and too-old query evidence without retrying",
    () async {
      final inconsistent = LibraryQuerySnapshot(
        snapshot: _querySnapshot(7).snapshot,
        timeline: _querySnapshot(8).timeline,
      );
      final catalog = _AtomicCatalog([
        Future.value(inconsistent),
        Future.value(_querySnapshot(7)),
      ]);
      final reader = LibraryQuerySnapshotReader(catalog);
      await expectLater(
        reader.load(query: const LibraryGalleryQuery()),
        throwsA(
          isA<LibraryCatalogFailure>().having(
            (error) => error.code,
            "code",
            "catalog_query_snapshot_invalid",
          ),
        ),
      );
      await expectLater(
        reader.loadCurrent(
          query: const LibraryGalleryQuery(),
          anchor: null,
          canPublish: () => true,
          minimumRevision: BigInt.from(8),
        ),
        throwsA(
          isA<LibraryCatalogFailure>().having(
            (error) => error.code,
            "code",
            "catalog_revision_stale",
          ),
        ),
      );
      expect(catalog.requests, hasLength(2));
      expect(catalog.separateReads, 0);
    },
  );
}

LibraryQuerySnapshot _querySnapshot(int revision, {String queryId = "query"}) =>
    LibraryQuerySnapshot(
      snapshot: LibrarySnapshot(
        catalogPath: "fixture.sqlite3",
        revision: BigInt.from(revision),
        queryId: queryId,
        roots: const [],
        assets: const [],
      ),
      timeline: LibraryTimeline(
        revision: BigInt.from(revision),
        queryId: queryId,
        totalItems: 0,
        buckets: const [],
      ),
    );

class _AtomicCatalog implements LibraryCatalog {
  _AtomicCatalog(this.responses);

  final List<Future<LibraryQuerySnapshot>> responses;
  final List<LibraryQueryAnchor?> requests = [];
  final List<bool> foregroundAtRead = [];
  final queries = <String>[];
  int separateReads = 0;

  @override
  Future<LibraryTimeSnapshot> resolveTimeIntent({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeIntent intent,
  }) => throw UnimplementedError();

  @override
  Future<LibraryQuerySnapshot> loadQuerySnapshot({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
  }) {
    requests.add(anchor);
    queries.add(query.searchText);
    foregroundAtRead.add(libraryForegroundReads.isBusy);
    return responses.removeAt(0);
  }

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) {
    separateReads += 1;
    throw StateError(
      "An independent page read can observe a newer publication",
    );
  }

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) {
    separateReads += 1;
    throw StateError(
      "An independent timeline read can observe a newer publication",
    );
  }

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) => throw UnimplementedError();

  @override
  Future<bool> unregisterRoot(String rootId) => throw UnimplementedError();
}
