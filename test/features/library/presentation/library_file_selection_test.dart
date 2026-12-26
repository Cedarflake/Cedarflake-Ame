import "dart:async";

import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_duplicate_review_controller.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_similar_review_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_gallery_group.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_similar_review.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_duplicate_workspace.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_cleanup_action.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_group_thumbnail.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_locations_sheet.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_results.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_history.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_photo_context_menu.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_sidebar_selection_icon.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/gallery_group_fixtures.dart";
import "../../../support/localized_test_app.dart";
import "../../../support/similar_review_fixtures.dart";
import "../support/file_operations_fixture.dart";
import "../support/library_organization_fixture.dart";

void main() {
  testWidgets("member tray separates group cleanup from selected files", (
    tester,
  ) async {
    for (final filter in [
      LibraryGalleryGroupFilter.exact,
      LibraryGalleryGroupFilter.similar,
    ]) {
      final backend = FileOperationsFixture();
      final key = filter == LibraryGalleryGroupFilter.exact
          ? LibraryExactGalleryGroupKey(reviewGroup.digest, BigInt.from(1024))
          : const LibrarySimilarGalleryGroupKey("similar-group");
      final query = LibraryGalleryQuery(rootId: "root", groupFilter: filter);
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(filter),
          overrides: applicationTestOverrides([
            libraryControllerProvider.overrideWith(ReviewFixtureLibrary.new),
            libraryFileOperationsProvider.overrideWithValue(backend),
            libraryGroupMemberCatalogProvider.overrideWithValue(
              LocationPageGroupCatalog(
                (_) async => const LibraryDuplicateLocationPage(
                  locationCount: 2,
                  locations: [
                    LibraryDuplicateLocation(
                      locationId: "one",
                      displayPath: r"C:\fixture\one.png",
                      availability: LibraryDuplicateAvailability.local,
                    ),
                    LibraryDuplicateLocation(
                      locationId: "two",
                      displayPath: r"C:\fixture\two.png",
                      availability: LibraryDuplicateAvailability.local,
                    ),
                  ],
                ),
              ),
            ),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryDuplicateLocationsSheet(
                galleryGroup: LibraryGalleryGroup(key: key, memberCount: 2),
                query: query,
                currentLocationId: "one",
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          filter == LibraryGalleryGroupFilter.exact
              ? testChinese.deleteDuplicatePhotos
              : testChinese.deleteSimilarPhotos,
        ),
      );
      await tester.pumpAndSettle();
      final cleanup = backend.selections.single as LibraryCleanupInGallery;
      expect(cleanup.selection.query, query);
      expect(cleanup.selection.allMatching, isFalse);
      expect(backend.appendedIds, [
        [key.entryId],
      ]);
      expect(backend.commands, isEmpty);
      expect(
        tester
            .widget<Checkbox>(
              find.byKey(const Key("library-file-permanent-delete")),
            )
            .value,
        isFalse,
      );
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey("duplicate-location-two")),
          matching: find.byType(LibrarySidebarSelectionIcon),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.deleteSelected));
      await tester.pumpAndSettle();
      expect(backend.selections.last, isA<LibraryFilesAtLocations>());
      final targets = backend.appendedLocations.single;
      expect(targets.single.locationId, "two");
      expect(targets.single.sourceGeneration, BigInt.one);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    "file selection uses the revision when the menu action is chosen",
    (tester) async {
      final backend = FileOperationsFixture();
      final menu = LibraryPhotoContextMenu();
      final container = ProviderContainer(
        overrides: applicationTestOverrides([
          libraryControllerProvider.overrideWith(_RefreshingLibrary.new),
          libraryOrganizationProvider.overrideWithValue(
            OrganizationServiceFixture(),
          ),
          libraryFileOperationsProvider.overrideWithValue(backend),
        ]),
      );
      addTearDown(menu.dispose);
      addTearDown(container.dispose);
      final library =
          container.read(libraryControllerProvider.notifier)
              as _RefreshingLibrary;
      library.showMergedGallery();
      var current = true;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: LocalizedTestApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  child: const Text("打开菜单"),
                  onPressed: () => menu.open(
                    context: context,
                    ref: ref,
                    position: const RelativeRect.fromLTRB(10, 40, 500, 0),
                    target: organizationTarget("one"),
                    isCurrent: () => current,
                    onOpen: () {},
                    onInformation: () {},
                    onCopyPath: () {},
                    onReveal: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("打开菜单"));
      await tester.pumpAndSettle();
      library.publishRevision(BigInt.two);
      await tester.tap(find.text(testChinese.deleteAction));
      await tester.pumpAndSettle();
      final selected = backend.selections.single as LibraryFileGroupsInGallery;
      expect(selected.selection.catalogRevision, BigInt.two);
      expect(selected.selection.assetIds, ["asset-one"]);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text("打开菜单"));
      await tester.pumpAndSettle();
      current = false;
      await tester.tap(find.text(testChinese.deleteAction));
      await tester.pumpAndSettle();
      expect(backend.selections, hasLength(1));
      expect(backend.commands, isEmpty);
    },
  );

  testWidgets(
    "cleanup scopes and completion preserve group selection authority",
    (tester) async {
      final backend = FileOperationsFixture()
        ..summary = const LibraryFileSelectionSummary(
          1,
          20,
          cleanup: LibraryDuplicateCleanupSummary(
            groups: 1,
            skippedGroups: 0,
            keptFiles: 2,
          ),
        );
      final workspace = LibraryDuplicateWorkspace(
        exact: LibraryDuplicateReviewController(ReviewFixtureService()),
        similar: LibrarySimilarReviewController(SimilarReviewFixture()),
      );
      addTearDown(workspace.dispose);
      await workspace.showView(LibraryDuplicateView.exact);
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            libraryControllerProvider.overrideWith(ReviewFixtureLibrary.new),
            libraryFileOperationsProvider.overrideWithValue(backend),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: AnimatedBuilder(
                animation: workspace,
                builder: (context, _) => Column(
                  children: [
                    LibraryDuplicateCleanupAction(workspace: workspace),
                    Expanded(
                      child: LibraryDuplicateResults(
                        workspace: workspace,
                        analyzing: false,
                        onOpen: (_, _) {},
                        onPreferExact: (_) {},
                        onLocations: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final view in [
        LibraryDuplicateView.exact,
        LibraryDuplicateView.similar,
      ]) {
        await workspace.showView(view);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        expect(
          (backend.selections.last as LibraryDuplicateCleanup).allGroups,
          isTrue,
        );
        expect(
          tester
              .widget<Checkbox>(
                find.byKey(const Key("library-file-permanent-delete")),
              )
              .value,
          isFalse,
        );
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
        await tester.pumpAndSettle();
        expect(
          find.text(view == LibraryDuplicateView.exact ? "删除重复图片" : "删除相似图片"),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        final selected = backend.selections.last as LibraryDuplicateCleanup;
        expect(selected.allGroups, isFalse);
        expect(selected.groups, hasLength(1));
        expect(
          selected.kind,
          view == LibraryDuplicateView.exact
              ? LibraryCleanupKind.exact
              : LibraryCleanupKind.similar,
        );
        expect(backend.appendedGroups.last, selected.groups);
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.isEmpty, isFalse);
        await tester.tap(
          find.text(view == LibraryDuplicateView.exact ? "查看重复图片" : "查看相似图片"),
        );
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.groups, selected.groups);
        expect(
          find.text(view == LibraryDuplicateView.exact ? "删除重复图片" : "删除相似图片"),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        expect(
          (backend.selections.last as LibraryDuplicateCleanup).groups,
          selected.groups,
        );
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        await workspace.showView(view);
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.groups, selected.groups);
        expect(
          tester
              .widget<LibraryDuplicateGroupThumbnail>(
                find.byType(LibraryDuplicateGroupThumbnail).first,
              )
              .selected,
          isTrue,
        );
        if (view == LibraryDuplicateView.similar) {
          await workspace.showView(view, degree: LibrarySimilarityDegree.broad);
          await tester.pumpAndSettle();
        } else {
          await tester.tap(find.text(testChinese.deselectPhoto));
          await tester.pumpAndSettle();
        }
        expect(workspace.cleanupSelection.isEmpty, isTrue);
        await tester.tap(
          find.text(view == LibraryDuplicateView.exact ? "查看重复图片" : "查看相似图片"),
        );
        await tester.pumpAndSettle();
        await workspace.showView(view);
        await tester.pumpAndSettle();
        expect(find.text(testChinese.deselectPhoto), findsNothing);
      }
      backend.summary = const LibraryFileSelectionSummary(
        0,
        0,
        cleanup: LibraryDuplicateCleanupSummary(
          groups: 0,
          skippedGroups: 0,
          keptFiles: 0,
        ),
      );
      await tester.tap(find.byKey(const Key("duplicate-cleanup")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.noPhotosToDelete), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, testChinese.deleteAction),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      expect(backend.commands, isEmpty);
      backend.summary = const LibraryFileSelectionSummary(
        1,
        20,
        cleanup: LibraryDuplicateCleanupSummary(
          groups: 1,
          skippedGroups: 0,
          keptFiles: 1,
        ),
      );
      await workspace.showView(LibraryDuplicateView.exact);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      for (final published in [0, 1]) {
        backend.task.result = LibraryFileProgress(
          phase: LibraryFileTaskPhase.finished,
          total: 1,
          processed: 1,
          published: published,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, testChinese.deleteAction),
        );
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.isEmpty, published > 0);
      }
      final released = Completer<void>();
      backend.task.closing = released.future;
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("duplicate-cleanup")));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, testChinese.deleteAction),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pump();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pump();
      released.complete();
      await tester.pumpAndSettle();
      expect(workspace.cleanupSelection.isEmpty, isFalse);
      await workspace.showView(LibraryDuplicateView.ignored);
      await tester.pumpAndSettle();
      expect(workspace.cleanupSelection.isEmpty, isTrue);
      expect(find.byKey(const Key("duplicate-cleanup")), findsNothing);
    },
  );

  testWidgets(
    "history retry displays its new result after the worker retires",
    (tester) async {
      final backend = FileOperationsFixture()..readFailure = true;
      final released = Completer<void>();
      backend.task.closing = released.future;
      LibraryFileRecord record(int id, LibraryFileRecordPhase phase) =>
          LibraryFileRecord(
            id: BigInt.from(id),
            action: LibraryFileAction.rename,
            source: r"C:\samples\before.png",
            destination: r"C:\samples\after.png",
            phase: phase,
            updatedAt: DateTime(2026, 11, 10),
            canContinueMove: false,
            canOpenRecycleBin: false,
            target: singlePhotoSelection().locations.single,
            canRetry: phase == LibraryFileRecordPhase.failed,
          );
      final failed = record(1, LibraryFileRecordPhase.failed);
      backend.records = [failed];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
          child: LocalizedTestApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLibraryFileHistory(context),
                  child: const Text("打开记录"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("打开记录"));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.fileHistoryUnavailable), findsOneWidget);
      expect(find.text(testChinese.noFileOperations), findsNothing);
      backend.readFailure = false;
      await tester.tap(find.text(testChinese.retry));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.fileHistoryUnavailable), findsNothing);
      expect(find.textContaining("before.png"), findsOneWidget);
      await tester.tap(find.text(testChinese.retry));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), "after.png");
      await tester.tap(find.widgetWithText(FilledButton, testChinese.rename));
      await tester.pumpAndSettle();
      expect(backend.commands.single.action, LibraryFileAction.rename);
      expect(find.text(testChinese.completed), findsNothing);
      backend.records = [record(2, LibraryFileRecordPhase.published), failed];
      released.complete();
      await tester.pumpAndSettle();
      expect(find.text(testChinese.completed), findsOneWidget);
      expect(find.text(testChinese.incomplete), findsOneWidget);
    },
  );
}

class _RefreshingLibrary extends OrganizationLibraryFixture {
  void showMergedGallery() {
    state = state.copyWith(
      query: state.query.copyWith(
        duplicateMode: LibraryGalleryDuplicateMode.merged,
      ),
    );
  }

  void publishRevision(BigInt revision) {
    state = state.copyWith(catalogRevision: revision);
  }
}
