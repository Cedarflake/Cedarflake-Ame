import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/messages/ame_message.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/domain/library_query_snapshot.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/domain/library_review.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/library_batch_fixture.dart";
import "../support/library_organization_fixture.dart";
import "../support/library_review_fixture.dart";
import "support/library_screen_fixture.dart";
import "../../../support/application_test_bindings.dart";
import "../../../support/localized_test_app.dart" show testChinese;

void main() {
  testWidgets(
    "review inherits the Library scope and keeps Organize navigation active",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = populatedScreenState(totalItems: 12);
      final review = ReviewServiceFixture();
      final organization = OrganizationServiceFixture()
        ..albumItems = [const LibraryOrganizationAlbum("a", "Travel")];
      final catalog = _Catalog(
        LibrarySnapshot(
          catalogPath: state.catalogPath!,
          revision: state.catalogRevision!,
          queryId: state.queryId,
          roots: state.roots,
          assets: state.assets,
        ),
      );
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
      expect(find.byKey(const Key("library-sidebar-favorites")), findsNothing);
      await tester.tap(find.byKey(const ValueKey("source-title-root-1")));
      await tester.pumpAndSettle();
      await _enterReview(tester);
      await tester.tap(find.byKey(const Key("library-sort-menu")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.fileName), findsOneWidget);
      await tester.tap(find.text(testChinese.newestAddedFirst));
      await tester.pumpAndSettle();
      expect(
        catalog.loadQueries.last.sortKey,
        LibraryGallerySortKey.libraryAdmission,
      );
      await tester.tap(find.byKey(const Key("library-sort-menu")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.ascending), findsNothing);
      await tester.tap(find.text(testChinese.fileName));
      await tester.pumpAndSettle();
      expect(catalog.loadQueries.last.sortKey, LibraryGallerySortKey.fileName);
      expect(catalog.loadQueries.last.rootId, "root-1");
      expect(
        catalog.loadQueries.last.organizationQueue,
        LibraryOrganizationQueue.pending,
      );
      expect(find.byKey(const Key("library-sidebar-library")), findsNothing);
      expect(
        tester
            .widget<ListTile>(find.byKey(const Key("organize-review")))
            .selected,
        isTrue,
      );
      await tester.tap(find.byKey(const Key("review-scope")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("review-scope-all")));
      await tester.pumpAndSettle();
      expect(catalog.loadQueries.last.rootId, isNull);
      expect(catalog.loadQueries.last.folderRelativePath, isNull);
      expect(
        catalog.loadQueries.last.organizationQueue,
        LibraryOrganizationQueue.pending,
      );
      await tester.tap(find.byKey(const Key("library-select-button")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("select-location-1")));
      await tester.pump();
      expect(find.text(testChinese.selectedItems(1)), findsOneWidget);
      for (final destination in [
        "workbench-duplicates",
        "library-sidebar-settings",
      ]) {
        await tester.tap(find.byKey(Key(destination)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
        await _enterReview(tester);
        expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
        expect(find.text(testChinese.selectedItems(1)), findsOneWidget);
        expect(
          container.read(libraryControllerProvider).query.organizationQueue,
          LibraryOrganizationQueue.pending,
        );
      }
      await tester.tap(find.byKey(const Key("workbench-albums")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
      for (final key in const [
        "library-sidebar-favorites",
        "library-sidebar-album-a",
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        expect(catalog.loadQueries.last.organizationQueue, isNull);
        await tester.tap(find.byKey(const Key("library-more-menu")));
        await tester.pumpAndSettle();
        expect(find.text(testChinese.selectAll), findsOneWidget);
        expect(find.text(testChinese.organizationMode), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key("workbench-gallery")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
      expect(
        container.read(libraryControllerProvider).query.organizationQueue,
        isNull,
      );
      expect(container.read(libraryControllerProvider).query.rootId, "root-1");
      await _enterReview(tester);
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      expect(find.text(testChinese.selectedItems(1)), findsOneWidget);
      expect(catalog.loadQueries.last.rootId, isNull);
      expect(
        catalog.loadQueries.last.organizationQueue,
        LibraryOrganizationQueue.pending,
      );
      expect(review.starts, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "Organize connects queues, coherent counts, deferred removal and page navigation",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = populatedScreenState(totalItems: 12).copyWith(
        query: const LibraryGalleryQuery(
          sortKey: LibraryGallerySortKey.fileName,
        ),
      );
      final review = ReviewServiceFixture();
      final batches = OrganizationBatchesFixture();
      final catalog = _Catalog(
        LibrarySnapshot(
          catalogPath: state.catalogPath!,
          revision: state.catalogRevision!,
          queryId: state.queryId,
          roots: state.roots,
          assets: state.assets,
        ),
      );
      final container = ProviderContainer(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(state),
          libraryCatalogProvider.overrideWithValue(catalog),
          libraryOrganizationProvider.overrideWithValue(
            OrganizationServiceFixture(),
          ),
          libraryOrganizationBatchesProvider.overrideWithValue(batches),
          libraryReviewProvider.overrideWithValue(review),
          libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
        ]),
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const AmeApp()),
      );
      await tester.pumpAndSettle();
      await _enterReview(tester);
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      expect(find.byKey(const Key("library-position-rail")), findsOneWidget);
      expect(find.byKey(const Key("library-review-resume")), findsNothing);
      final scope = find.byKey(const Key("review-scope"));
      final reviewToolbar = find.byKey(const Key("library-review-toolbar"));
      final browsingToolbar = find.byKey(const Key("library-browsing-toolbar"));
      expect(
        tester.getRect(reviewToolbar).top,
        greaterThan(tester.getRect(browsingToolbar).bottom),
      );
      expect(
        tester.getRect(scope).top,
        greaterThan(tester.getRect(browsingToolbar).bottom),
      );
      expect(
        tester.getRect(scope).right,
        lessThan(tester.getRect(reviewToolbar).left),
      );
      expect(
        tester.getRect(scope).center.dy,
        closeTo(tester.getRect(reviewToolbar).center.dy, .5),
      );
      expect(
        tester.getRect(reviewToolbar).right,
        closeTo(tester.getRect(browsingToolbar).right, .1),
      );
      expect(
        find.text(testChinese.organizationCounts(12, 4, 6, 1)),
        findsOneWidget,
      );
      expect(find.text(testChinese.unknownCaptureDate), findsNothing);
      expect(review.starts, isEmpty);
      await tester.tap(find.byKey(const Key("library-review-queues")));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey("library-review-queue-deferred")),
      );
      await tester.pumpAndSettle();
      expect(
        container.read(libraryControllerProvider).query.organizationQueue,
        LibraryOrganizationQueue.deferred,
      );
      await _more(tester, testChinese.selectAll);
      expect(
        tester.getRect(reviewToolbar).top,
        greaterThan(
          tester
              .getRect(find.byKey(const Key("library-selection-toolbar")))
              .bottom,
        ),
      );
      expect(find.byKey(const Key("library-review-menu-defer")), findsNothing);
      await tester.tap(find.byKey(const Key("library-review-actions-menu")));
      await tester.pumpAndSettle();
      final remove = find.byKey(const Key("library-review-menu-defer"));
      expect(
        find.descendant(
          of: remove,
          matching: find.text(testChinese.removeFromLater),
        ),
        findsOneWidget,
      );
      await tester.tap(remove);
      await tester.pumpAndSettle();
      final action =
          batches.batches.single.writes.single.action
              as LibraryBatchProgressChange;
      expect(action.action, LibraryProgressAction.restore);
      expect(batches.selections.single.allMatching, isTrue);
      expect(review.checkpoints, isEmpty);
      await tester.tap(find.byKey(const Key("library-more-menu")));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is PopupMenuItem<Object?>,
          ),
          matching: find.text(testChinese.fileOperationHistory),
        ),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey("duplicate-view-exact")));
      await tester.pumpAndSettle();
      expect(
        container.read(libraryWorkbenchControllerProvider),
        LibraryWorkspace.duplicates,
      );
      await tester.tap(find.byKey(const Key("workbench-gallery")));
      await tester.pumpAndSettle();
      expect(container.read(libraryControllerProvider).query, state.query);
      expect(find.byKey(const Key("library-review-toolbar")), findsNothing);
      expect(find.byKey(const Key("library-position-rail")), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("workbench-albums")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.chooseAlbum), findsOneWidget);
      container
          .read(ameNotificationControllerProvider.notifier)
          .publish(
            const AmeNotificationDraft(
              title: AmeRawMessage("相册归属冲突"),
              message: AmeRawMessage("1 组图片需要选择相册，已放入稍后整理。"),
              severity: AmeNotificationSeverity.warning,
              actionId: "library.open-conflicts",
              actionLabel: AmeRawMessage("查看"),
            ),
          );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("notification-primary-action")));
      await tester.pumpAndSettle();
      expect(
        container.read(libraryWorkbenchControllerProvider),
        LibraryWorkspace.review,
      );
      expect(
        container.read(libraryControllerProvider).query.organizationQueue,
        LibraryOrganizationQueue.deferred,
      );
      expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    },
  );
}

Future<void> _enterReview(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key("workbench-duplicates")));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key("organize-review")));
  await tester.pumpAndSettle();
}

Future<void> _more(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key("library-more-menu")));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate((widget) => widget is PopupMenuItem<Object?>),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

class _Catalog extends RecordingQueryCatalog {
  _Catalog(super.snapshot);
  @override
  Future<LibraryQuerySnapshot> loadQuerySnapshot({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
  }) async {
    final result = await super.loadQuerySnapshot(
      maxItems: maxItems,
      query: query,
      anchor: anchor,
    );
    return LibraryQuerySnapshot(
      snapshot: result.snapshot,
      timeline: result.timeline,
      organizationCounts: const LibraryOrganizationCounts(
        total: 12,
        pending: 6,
        deferred: 1,
        organized: 4,
        ignored: 1,
      ),
    );
  }
}
