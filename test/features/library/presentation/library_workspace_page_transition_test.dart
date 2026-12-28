import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_people.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/library_places.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/on_this_day.dart";
import "package:cedarflake_ame/features/library/application/ports/library_people_store.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/application/ports/library_place_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_people.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_place.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_loading_region.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_place_geography.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/duplicate_review_fixtures.dart";
import "../support/library_organization_fixture.dart";
import "../support/library_review_fixture.dart";
import "support/library_screen_fixture.dart";

void main() {
  testWidgets(
    "quality updates leave Organize usable and cannot replace its queue",
    (tester) async {
      final fixture = await _openQuality(tester);
      final container = fixture.container;
      final before = container.read(libraryControllerProvider);
      expect(before.query.metadataFilter.quality?.cursor, 1);
      final pending = Completer<void>();
      fixture.catalog.firstQualityRead = pending;
      fixture.quality.cursor++;
      await container.read(libraryQualityIndexProvider)!.inspect();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(fixture.catalog.firstQualityRead, isNull);
      final during = container.read(libraryControllerProvider);
      expect(during.isRefreshingQuery, isFalse);
      expect(during.timeline, same(before.timeline));
      expect(during.query, before.query);
      final review = find.byKey(const Key("organize-review"));
      expect(tester.widget<ListTile>(review).onTap, isNotNull);
      expect(
        container.read(libraryControllerProvider).assets,
        same(before.assets),
      );
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      final queue = container.read(libraryControllerProvider).query;
      expect(queue.organizationQueue, LibraryOrganizationQueue.pending);
      expect(queue.metadataFilter.quality, isNull);
      pending.complete();
      await tester.pumpAndSettle();
      expect(container.read(libraryControllerProvider).query, queue);
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
    },
  );

  testWidgets(
    "quality merges cursor updates and respects a later issue choice",
    (tester) async {
      final fixture = await _openQuality(tester);
      final container = fixture.container;
      final catalog = fixture.catalog;
      final index = container.read(libraryQualityIndexProvider)!;
      final reads = catalog.qualityReads;
      LibraryGalleryQuery displayed() =>
          container.read(libraryControllerProvider).query;
      final smallLabel = find.descendant(
        of: find.byKey(const ValueKey("quality-page-small")),
        matching: find.byType(Text),
      );

      Future<void> advance() async {
        fixture.quality.cursor++;
        await index.inspect();
        await tester.pump(Duration.zero);
      }

      expect(tester.widget<Text>(smallLabel).data, contains("0"));
      final slow = Completer<void>();
      catalog.firstQualityRead = slow;
      fixture.quality.smallCount = 1;
      await advance();
      expect(reads.last, 2);
      await advance();
      await advance();
      expect(reads.last, 2);
      expect(displayed().metadataFilter.quality?.cursor, 1);
      expect(tester.widget<Text>(smallLabel).data, contains("0"));
      slow.complete();
      await tester.pumpAndSettle();
      expect(reads, isNot(contains(3)));
      expect(displayed().metadataFilter.quality?.cursor, 4);
      expect(tester.widget<Text>(smallLabel).data, contains("1"));

      // A recount can invalidate a matching file without advancing the cursor.
      fixture.quality.smallCount = 0;
      await index.inspect();
      final late = Completer<void>();
      catalog.firstQualityRead = late;
      await advance();
      expect(reads.last, 5);
      expect(tester.widget<Text>(smallLabel).data, contains("0"));
      await tester.tap(find.byKey(const ValueKey("quality-page-underexposed")));
      await tester.pumpAndSettle();
      final selected = displayed();
      expect(selected.metadataFilter.quality, (
        issue: LibraryQualityIssue.underexposed,
        cursor: 5,
      ));
      late.completeError(StateError("obsolete cursor"));
      await tester.pumpAndSettle();
      expect(displayed(), selected);
      expect(find.byKey(const Key("library-query-failure")), findsNothing);
    },
  );

  testWidgets(
    "a failed check exposes committed photos and keeps retry usable",
    (tester) async {
      final fixture = await _openQuality(tester, cursor: 0);
      LibraryState displayed() =>
          fixture.container.read(libraryControllerProvider);
      expect(displayed().assets, isEmpty);

      fixture.quality.failure = const LibraryIndexProgress(
        LibraryIndexStage.failed,
        completed: 1,
        total: 3,
        cursor: 7,
        hasRecords: true,
        qualityCounts: {LibraryQualityIssue.underexposed: 1},
      );
      await tester.tap(find.byKey(const Key("enable-quality")));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(fixture.catalog.qualityReads.last, 7);
      await tester.pumpAndSettle();
      expect(displayed().query.metadataFilter.quality, (
        issue: LibraryQualityIssue.underexposed,
        cursor: 7,
      ));
      expect(displayed().assets, hasLength(1));

      final retry = find.byKey(const Key("retry-quality"));
      fixture.quality.failure = const LibraryIndexProgress(
        LibraryIndexStage.failed,
      );
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(fixture.quality.attempts, [false, true]);
      expect(displayed().query.metadataFilter.quality?.cursor, 7);
      expect(displayed().assets, hasLength(1));
      expect(retry, findsOneWidget);
    },
  );

  testWidgets("quality shows the failed query and lets the user retry", (
    tester,
  ) async {
    final firstRead = Completer<void>();
    final fixture = _fixture(firstQualityRead: firstRead);
    await _mount(tester, fixture);
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("organize-quality")));
    await tester.pump();
    for (var frame = 0; frame < 50; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final quality = find.byKey(const Key("quality-page-transition"));
    final feedback = find.descendant(
      of: quality,
      matching: find.byType(LibraryGalleryLoadingRegion),
    );
    expect(tester.widget<FadeTransition>(quality).opacity.value, 1);
    expect(
      tester.widget<LibraryGalleryLoadingRegion>(feedback).isLoading,
      isTrue,
    );
    firstRead.completeError(StateError("quality unavailable"));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 30),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
    final retry = find.byKey(const Key("library-query-retry"));
    expect(tester.widget<FadeTransition>(quality).opacity.value, 1);
    expect(
      tester.widget<LibraryGalleryLoadingRegion>(feedback).isLoading,
      isFalse,
    );
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(tester.widget<FadeTransition>(quality).opacity.value, 1);
    expect(
      fixture.container
          .read(libraryControllerProvider)
          .query
          .metadataFilter
          .quality,
      isNotNull,
    );
  });

  testWidgets("Albums offers a working retry when leaving Quality fails", (
    tester,
  ) async {
    final fixture = await _openQuality(tester);

    final controller = fixture.container;
    expect(
      controller.read(libraryControllerProvider).query.metadataFilter.quality,
      isNotNull,
    );
    fixture.catalog.failOpeningAlbums = true;
    await tester.tap(find.byKey(const Key("workbench-albums")));
    await tester.pumpAndSettle();
    expect(fixture.catalog.failOpeningAlbums, isFalse);
    final retry = find.byKey(const Key("library-query-retry"));
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(
      controller.read(libraryControllerProvider).query.metadataFilter.quality,
      isNull,
    );

    await tester.tap(find.byKey(const Key("library-sidebar-memories")));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("memory-all-2025")), findsOneWidget);
  });

  testWidgets("albums, memories, people, places and quality fade through", (
    tester,
  ) async {
    await tester.runAsync(LibraryPlaceGeography.load);
    final fixture = _fixture();
    await _mount(tester, fixture);

    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("workbench-albums")),
      const Key("library-albums-landing-page-transition"),
      label: "albums landing",
    );

    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("library-sidebar-memories")),
      const Key("memory-page-transition"),
      label: "memory",
    );
    expect(find.byKey(const ValueKey("memory-all-2025")), findsOneWidget);
    await _tapAndExpectExitFade(
      tester,
      find.byKey(const ValueKey("memory-all-2025")),
      const Key("memory-page-transition"),
      label: "memory year",
    );
    expect(
      fixture.container.read(libraryControllerProvider).query.collection,
      const LibraryGalleryCollection.onThisDay(today: "2026-12-18", year: 2025),
    );
    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("library-album-back")),
      const Key("memory-page-transition"),
      label: "memory overview return",
    );

    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("library-sidebar-people")),
      const Key("people-page-transition"),
      label: "people",
    );
    expect(
      fixture.container.read(libraryControllerProvider).query.collection,
      const LibraryPersonCollection(personId: 1, cursor: 8),
    );
    await _tapAndExpectFade(
      tester,
      find.byKey(const ValueKey("person-2")),
      const Key("people-page-transition"),
      label: "person switch",
    );
    expect(
      fixture.container.read(libraryControllerProvider).query.collection,
      const LibraryPersonCollection(personId: 2, cursor: 8),
    );

    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("library-sidebar-places")),
      const Key("places-page-transition"),
      label: "places",
    );
    expect(find.byKey(const Key("places-overview")), findsOneWidget);
    await _tapAndExpectFade(
      tester,
      find.byKey(const ValueKey("place-2")),
      const Key("places-page-transition"),
      label: "place detail",
    );
    expect(find.byKey(const Key("places-overview")), findsNothing);
    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("library-album-back")),
      const Key("places-page-transition"),
      label: "places overview return",
    );
    expect(find.byKey(const Key("places-overview")), findsOneWidget);

    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await _tapAndExpectFade(
      tester,
      find.byKey(const Key("organize-quality")),
      const Key("quality-page-transition"),
      label: "quality",
    );
    await _tapAndExpectFade(
      tester,
      find.byKey(const ValueKey("quality-page-underexposed")),
      const Key("quality-page-transition"),
      label: "quality issue switch",
    );
    expect(
      fixture.container
          .read(libraryControllerProvider)
          .query
          .metadataFilter
          .quality
          ?.issue,
      LibraryQualityIssue.underexposed,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<_Fixture> _openQuality(WidgetTester tester, {int cursor = 1}) async {
  final fixture = _fixture();
  fixture.quality.cursor = cursor;
  await _mount(tester, fixture);
  await tester.tap(find.byKey(const Key("workbench-duplicates")));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key("organize-quality")));
  await tester.pumpAndSettle();
  return fixture;
}

Future<void> _mount(WidgetTester tester, _Fixture fixture) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(fixture.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: fixture.container,
      child: const AmeApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAndExpectFade(
  WidgetTester tester,
  Finder target,
  Key transitionKey, {
  required String label,
}) async {
  expect(target, findsOneWidget, reason: "$label entry");
  await tester.tap(target);
  final transition = find.byKey(transitionKey);
  final opacities = <double>[];
  var reachedBottom = false;
  for (var frame = 0; frame < 300; frame += 1) {
    await tester.pump(const Duration(milliseconds: 16));
    if (transition.evaluate().isNotEmpty) {
      final value = tester.widget<FadeTransition>(transition).opacity.value;
      opacities.add(value);
      if (value < 0.02) reachedBottom = true;
      if (reachedBottom && value >= 0.999) break;
    }
  }
  expect(
    reachedBottom,
    isTrue,
    reason: "$label should start hidden: $opacities",
  );
  final entry = opacities.skipWhile((value) => value >= 0.02);
  expect(
    entry.any((value) => value >= 0.02 && value < 0.999),
    isTrue,
    reason: "$label should fade in: $opacities",
  );
  await tester.pumpAndSettle();
  expect(
    tester.widget<FadeTransition>(transition).opacity.value,
    1,
    reason: "$label settled opacity",
  );
}

Future<void> _tapAndExpectExitFade(
  WidgetTester tester,
  Finder target,
  Key transitionKey, {
  required String label,
}) async {
  expect(target, findsOneWidget, reason: "$label entry");
  await tester.tap(target);
  final transition = find.byKey(transitionKey);
  final opacities = <double>[];
  for (var frame = 0; frame < 180; frame += 1) {
    await tester.pump(const Duration(milliseconds: 16));
    if (transition.evaluate().isEmpty) break;
    opacities.add(tester.widget<FadeTransition>(transition).opacity.value);
  }
  expect(
    opacities.any((value) => value > 0 && value < 1),
    isTrue,
    reason: "$label should fade out: $opacities",
  );
  expect(transition, findsNothing, reason: "$label exit");
  await tester.pumpAndSettle();
}

typedef _Fixture = ({
  ProviderContainer container,
  _MonthCatalog catalog,
  _QualityService quality,
  void Function() dispose,
});

_Fixture _fixture({Completer<void>? firstQualityRead}) {
  final state = populatedScreenState(totalItems: 1);
  final catalog = _MonthCatalog(
    LibrarySnapshot(
      catalogPath: state.catalogPath!,
      revision: state.catalogRevision!,
      queryId: state.queryId,
      roots: state.roots,
      assets: state.assets,
    ),
  )..firstQualityRead = firstQualityRead;
  final activity = LibraryForegroundReads();
  final quality = _QualityService();
  final qualityIndex = LibraryPhotoIndexController(
    quality,
    LibraryPhotoIndex.quality,
    activity,
  );
  final peopleStore = _PeopleStore();
  final peopleIndex = LibraryPhotoIndexController(
    peopleStore,
    LibraryPhotoIndex.people,
    activity,
  );
  final placesReader = _PlacesReader();
  final placesIndex = LibraryPhotoIndexController(
    placesReader,
    LibraryPhotoIndex.places,
    activity,
  );
  final container = ProviderContainer(
    overrides: applicationTestOverrides([
      initialLibraryStateProvider.overrideWithValue(state),
      libraryCatalogProvider.overrideWithValue(catalog),
      libraryOrganizationProvider.overrideWithValue(
        OrganizationServiceFixture(),
      ),
      libraryReviewProvider.overrideWithValue(ReviewServiceFixture()),
      libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
      libraryQualityIndexProvider.overrideWithValue(qualityIndex),
      libraryPeopleProvider.overrideWithValue(
        LibraryPeople(peopleIndex, peopleStore),
      ),
      libraryPlacesProvider.overrideWithValue(
        LibraryPlaces(placesIndex, placesReader),
      ),
      localGalleryDateProvider.overrideWithValue("2026-12-18"),
    ]),
  );
  void dispose() {
    container.dispose();
    for (final index in [qualityIndex, peopleIndex, placesIndex]) {
      index.close();
      index.dispose();
    }
    activity.dispose();
  }

  return (
    container: container,
    catalog: catalog,
    quality: quality,
    dispose: dispose,
  );
}

class _MonthCatalog extends RecordingQueryCatalog {
  _MonthCatalog(super.snapshot);
  Completer<void>? firstQualityRead;
  final qualityReads = <int>[];
  bool failOpeningAlbums = false;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    if (failOpeningAlbums && query.metadataFilter.quality == null) {
      failOpeningAlbums = false;
      throw StateError("catalog unavailable");
    }
    if (query.metadataFilter.quality case final quality?) {
      qualityReads.add(quality.cursor);
    }
    if (query.metadataFilter.quality != null && firstQualityRead != null) {
      final pending = firstQualityRead!;
      firstQualityRead = null;
      await pending.future;
    }
    if (query.metadataFilter.quality?.cursor == 0) {
      return LibrarySnapshot(
        catalogPath: snapshot.catalogPath,
        revision: snapshot.revision,
        queryId: snapshot.queryId,
        roots: snapshot.roots,
        assets: const [],
      );
    }
    return super.load(
      maxItems: maxItems,
      query: query,
      after: after,
      before: before,
    );
  }

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async {
    final empty = query.metadataFilter.quality?.cursor == 0;
    return LibraryTimeline(
      revision: snapshot.revision,
      queryId: snapshot.queryId,
      totalItems: empty ? 0 : snapshot.assets.length,
      buckets: [
        if (!empty)
          const LibraryTimeBucket(
            monthKey: "2025-12",
            itemCount: 1,
            aspectRatioSum: 1.0,
          ),
      ],
    );
  }
}

class _QualityService extends Fake implements LibraryPhotoIndexService {
  int cursor = 1;
  int smallCount = 0;
  late LibraryIndexProgress failure;
  final attempts = <bool>[];

  @override
  Future<LibraryIndexJob> start(
    LibraryPhotoIndex kind, {
    required bool enable,
    bool download = false,
    required bool retry,
  }) async {
    attempts.add(retry);
    return _FailedCheck(failure);
  }

  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async {
    if (cursor == 0) return const LibraryIndexProgress(LibraryIndexStage.off);
    return LibraryIndexProgress(
      LibraryIndexStage.finished,
      completed: 2,
      total: 2,
      cursor: cursor,
      hasRecords: true,
      qualityCounts: {
        LibraryQualityIssue.softFocus: 1,
        LibraryQualityIssue.underexposed: 1,
        LibraryQualityIssue.small: smallCount,
      },
    );
  }
}

class _FailedCheck extends Fake implements LibraryIndexJob {
  _FailedCheck(this.failure);

  final LibraryIndexProgress failure;

  @override
  Future<LibraryIndexProgress> progress({required bool foregroundBusy}) async =>
      failure;

  @override
  Future<void> close() async {}
}

class _PeopleStore extends Fake
    implements LibraryPeopleStore, LibraryPhotoIndexService {
  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      const LibraryIndexProgress(
        LibraryIndexStage.finished,
        completed: 1,
        total: 1,
        cursor: 8,
        hasRecords: true,
      );

  @override
  Future<LibraryPeoplePage> page({
    required int cursor,
    required int offset,
  }) async => (
    people: [
      LibraryPerson(
        id: 1,
        revision: 1,
        name: "Ame",
        files: 1,
        cover: reviewAsset("one"),
        bounds: (left: 0, top: 0, right: 1, bottom: 1),
      ),
      LibraryPerson(
        id: 2,
        revision: 1,
        name: "Sam",
        files: 1,
        cover: reviewAsset("two"),
        bounds: (left: 0, top: 0, right: 1, bottom: 1),
      ),
    ],
    nextOffset: null,
    hasRecords: true,
  );

  @override
  Future<int> rename({
    required int id,
    required int revision,
    required String name,
  }) async => revision + 1;
}

class _PlacesReader extends Fake
    implements LibraryPlaceReader, LibraryPhotoIndexService {
  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      const LibraryIndexProgress(
        LibraryIndexStage.finished,
        completed: 1,
        total: 1,
        cursor: 8,
        hasRecords: true,
      );

  @override
  Future<LibraryPlacePage> page({
    required int cursor,
    required int offset,
  }) async => (
    groups: [
      (
        area: (
          id: 2,
          center: (latitudeE5: 3025000, longitudeE5: 12015000),
          english: "Hangzhou",
          chinese: "杭州",
          japanese: "",
        ),
        files: 1,
        cover: reviewAsset("one"),
      ),
    ],
    nextOffset: null,
  );

  @override
  Future<LibraryCoordinates?> coordinates(
    String location,
    BigInt generation,
  ) async => null;
}
