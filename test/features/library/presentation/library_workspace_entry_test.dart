import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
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
