import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_organization_publication.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_albums_sidebar.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_header.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/library_organization_fixture.dart";
import "../support/library_review_fixture.dart";
import "support/library_screen_fixture.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/localized_test_app.dart" show testChinese;

void main() {
  testWidgets(
    "first Albums visit during mode entry keeps collection actions usable",
    (tester) async {
      final review = _PendingEntry();
      final catalog = await _mount(tester, review);
      await tester.tap(find.byKey(const Key("library-more-menu")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.organizationMode), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("workbench-duplicates")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("organize-review")));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key("workbench-albums")));
      await tester.pump();
      expect(find.byType(LibraryAlbumsLanding), findsOneWidget);
      expect(find.byType(LibraryGalleryHeader), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
      await tester.tap(find.byKey(const Key("library-sidebar-album-a")));
      await tester.pumpAndSettle();
      expect(
        catalog.loadQueries.last.collection,
        const LibraryGalleryCollection.album("a"),
      );
      review.boundary.complete(BigInt.one);
      await tester.pumpAndSettle();
      expect(
        catalog.loadQueries.last.collection,
        const LibraryGalleryCollection.album("a"),
      );
      await tester.tap(find.byKey(const Key("library-sidebar-favorites")));
      await tester.pumpAndSettle();
      expect(
        catalog.loadQueries.last.collection,
        const LibraryGalleryCollection.favorites(),
      );
      await tester.tap(find.byKey(const Key("workbench-duplicates")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("organize-review")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      expect(
        catalog.loadQueries.last.organizationQueue,
        LibraryOrganizationQueue.pending,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("retrying first review opens the queue and its actions", (
    tester,
  ) async {
    final review = ReviewServiceFixture();
    final catalog = await _mount(
      tester,
      review,
      createCatalog: _FailFirstQueue.new,
    );
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("organize-review")));
    await tester.pumpAndSettle();
    final retry = find.byKey(const Key("library-query-retry"));
    expect(retry.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key("library-photo-wall")), findsNothing);
    expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
    review.arrivalBoundary = BigInt.from(17);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
    expect(find.byKey(const Key("library-photo-wall")), findsOneWidget);
    await tester.tap(find.byKey(const Key("library-review-queues")));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey("library-review-queue-deferred")),
    );
    await tester.pumpAndSettle();
    expect(
      catalog.loadQueries.last.organizationQueue,
      LibraryOrganizationQueue.deferred,
    );
    expect(catalog.loadQueries.last.newSinceAdmission, BigInt.from(17));
    expect(review.starts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets("leaving a removed album follows Review without a retry notice", (
    tester,
  ) async {
    final (container, catalog) = await _openAlbum(tester);
    final publication = container.read(libraryOrganizationPublicationProvider);
    final pending = catalog.holdReturn();
    final refresh = publication.refresh(
      const LibraryOrganizationChange.albumRetired("a"),
    );
    await tester.pump();
    expect(catalog.returnQueries, hasLength(1));

    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("organize-review")));
    await tester.pumpAndSettle();
    final queue = container.read(libraryControllerProvider).query;
    expect(queue.organizationQueue, LibraryOrganizationQueue.pending);
    pending.complete();
    await tester.pumpAndSettle();
    await refresh;
    expect(container.read(libraryControllerProvider).query, queue);
    expect(_refreshPending(container), isFalse);
    expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
    await tester.tap(find.byKey(const Key("workbench-albums")));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryAlbumsLanding), findsOneWidget);
  });

  testWidgets("album removal only clears retries for its own failed query", (
    tester,
  ) async {
    final (container, catalog) = await _openAlbum(tester);
    final controller = container.read(libraryControllerProvider.notifier);
    final publication = container.read(libraryOrganizationPublicationProvider);
    final current = container.read(libraryControllerProvider).query;
    catalog.failNextRead = true;
    expect(
      await controller.updateQuery(current.copyWith(searchText: "failed")),
      isFalse,
    );
    await tester.pumpAndSettle();
    final retry = find.byKey(const Key("library-query-retry"));
    expect(retry, findsOneWidget);
    await publication.refresh(
      const LibraryOrganizationChange.albumRetired("other"),
    );
    await tester.pumpAndSettle();
    expect(retry.hitTestable(), findsOneWidget);
    catalog.failNextRead = true;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(catalog.failNextRead, isFalse);
    expect(retry, findsOneWidget);
    await publication.refresh(
      const LibraryOrganizationChange.albumRetired("a"),
    );
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.byType(LibraryAlbumsLanding), findsOneWidget);
  });

  for (final rule in [false, true]) {
    testWidgets(
      "failed album removal refresh retries the right scope, rule=$rule",
      (tester) async {
        final (container, catalog) = await _openAlbum(tester);
        final controller = container.read(libraryControllerProvider.notifier);
        const album = LibraryAlbumCollection("a");
        final query = LibraryGalleryQuery(
          collection: rule
              ? LibraryRuleCollection(
                  (id: BigInt.one, revision: BigInt.one, name: "Spring"),
                  album,
                  null,
                )
              : album,
          sortKey: LibraryGallerySortKey.fileName,
          searchText: "filter",
          rootId: "root",
        );
        expect(await controller.updateQuery(query), isTrue);
        await tester.pumpAndSettle();
        final publication = container.read(
          libraryOrganizationPublicationProvider,
        );
        final pending = catalog.holdReturn();
        final refresh = publication.refresh(
          const LibraryOrganizationChange.albumRetired("a"),
        );
        await tester.pump();
        expect(catalog.returnQueries, hasLength(1));
        pending.completeError(StateError("catalog unavailable"));
        await tester.pumpAndSettle();
        await refresh;
        expect(_refreshPending(container), isTrue);
        expect(container.read(libraryControllerProvider).query, query);

        await tester.tap(find.byKey(const Key("notification-primary-action")));
        await tester.pumpAndSettle();
        expect(_refreshPending(container), isFalse);
        final replacement = query.copyWith(
          collection: const LibraryGalleryCollection.library(),
          rootId: null,
          searchText: rule ? "" : "filter",
        );
        expect(container.read(libraryControllerProvider).query, replacement);
        expect(catalog.returnQueries, [replacement, replacement]);
        expect(find.byType(LibraryAlbumsLanding), findsOneWidget);
      },
    );
  }
}

Future<(ProviderContainer, _AlbumCatalog)> _openAlbum(
  WidgetTester tester,
) async {
  final catalog = await _mount(
    tester,
    ReviewServiceFixture(),
    createCatalog: _AlbumCatalog.new,
  );
  await tester.tap(find.byKey(const Key("workbench-albums")));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key("library-sidebar-album-a")));
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(LibraryGalleryHeader)),
    listen: false,
  );
  expect(
    container.read(libraryControllerProvider).query.collection,
    const LibraryAlbumCollection("a"),
  );
  return (container, catalog as _AlbumCatalog);
}

bool _refreshPending(ProviderContainer container) {
  final notifications = container.read(ameNotificationControllerProvider);
  return notifications.history.any(
    (entry) =>
        entry.actionId == "organization.refresh" &&
        notifications.pendingIds.contains(entry.id),
  );
}

class _AlbumCatalog extends RecordingQueryCatalog {
  _AlbumCatalog(super.snapshot);
  final returnQueries = <LibraryGalleryQuery>[];
  bool failNextRead = false;
  Completer<void>? _return;

  Completer<void> holdReturn() {
    returnQueries.clear();
    return _return = Completer<void>();
  }

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    if (failNextRead) {
      failNextRead = false;
      throw StateError("failed album query");
    }
    if (query.collection is LibraryAllCollection &&
        query.organizationQueue == null) {
      returnQueries.add(query);
      final waiting = _return;
      _return = null;
      if (waiting != null) await waiting.future;
    }
    return super.load(
      maxItems: maxItems,
      query: query,
      after: after,
      before: before,
    );
  }
}

Future<RecordingQueryCatalog> _mount(
  WidgetTester tester,
  ReviewServiceFixture review, {
  RecordingQueryCatalog Function(LibrarySnapshot) createCatalog =
      RecordingQueryCatalog.new,
}) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final state = populatedScreenState(totalItems: 1);
  final catalog = createCatalog(
    LibrarySnapshot(
      catalogPath: state.catalogPath!,
      revision: state.catalogRevision!,
      queryId: state.queryId,
      roots: state.roots,
      assets: state.assets,
    ),
  );
  final organization = OrganizationServiceFixture()
    ..albumItems = [const LibraryOrganizationAlbum("a", "Travel")];
  final container = ProviderContainer(
    overrides: applicationTestOverrides([
      initialLibraryStateProvider.overrideWithValue(state),
      libraryCatalogProvider.overrideWithValue(catalog),
      libraryOrganizationProvider.overrideWithValue(organization),
      libraryReviewProvider.overrideWithValue(review),
      libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
    ]),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AmeApp()),
  );
  await tester.pumpAndSettle();
  return catalog;
}

class _FailFirstQueue extends RecordingQueryCatalog {
  _FailFirstQueue(super.snapshot);
  bool _failed = false;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) {
    if (!_failed && query.organizationQueue != null) {
      _failed = true;
      throw StateError("queue unavailable");
    }
    return super.load(
      maxItems: maxItems,
      query: query,
      after: after,
      before: before,
    );
  }
}

class _PendingEntry extends ReviewServiceFixture {
  final boundary = Completer<BigInt>();

  @override
  Future<BigInt> admissionBoundary() => boundary.future;
}
