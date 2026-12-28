import "dart:async";

import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_duplicate_review.dart";
import "package:cedarflake_ame/features/library/application/library_duplicate_review_controller.dart";
import "package:cedarflake_ame/features/library/application/library_exact_analysis_controller.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_duplicate_review.dart";
import "package:cedarflake_ame/features/library/domain/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_duplicate_workspace.dart";
import "package:cedarflake_ame/features/library/presentation/pages/library_duplicates_page.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_image_viewer.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_fade.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:cedarflake_ame/features/library/application/library_similar_review_controller.dart";

import "support/application_test_bindings.dart";
import "support/duplicate_review_fixtures.dart";
import "support/localized_test_app.dart";
import "support/similar_review_fixtures.dart";

void main() {
  test(
    "comparison survives publication and releases only a replaced copy",
    () async {
      final service = ReviewFixtureService()
        ..secondAvailability = LibraryDuplicateAvailability.local;
      final workspace = LibraryDuplicateWorkspace(
        exact: LibraryDuplicateReviewController(service),
        similar: LibrarySimilarReviewController(SimilarReviewFixture()),
      );
      addTearDown(workspace.dispose);
      await workspace.showView(LibraryDuplicateView.exact);
      await workspace.openGroup(workspace.groupAt(0)!);
      workspace.toggleComparison(reviewAsset("two"));
      service.pendingMembers = Completer();
      final refreshing = workspace.catalogChanged();
      workspace.toggleComparison(reviewAsset("one"));
      expect(workspace.comparison.map((asset) => asset.locationId), [
        "two",
        "one",
      ]);
      final refreshed = service.members;
      service.pendingMembers!.complete(refreshed);
      await refreshing;
      expect(
        workspace.comparison,
        refreshed.locations.reversed.map((m) => m.asset),
      );

      service.pendingMembers = Completer()
        ..complete(
          LibraryDuplicateReviewLocations(
            locations: [refreshed.locations.first],
            nextLocationId: "one",
            decision: refreshed.decision,
          ),
        );
      await workspace.catalogChanged();
      expect(workspace.exact.memberWindow.cachedItemCount, 1);
      expect(workspace.canOpenComparison, isTrue);

      final replacement = reviewAsset("one", generation: 2);
      service.pendingMembers = Completer()
        ..complete(
          LibraryDuplicateReviewLocations(
            locations: [
              LibraryDuplicateReviewLocation(
                asset: replacement,
                availability: LibraryDuplicateAvailability.local,
              ),
              refreshed.locations.last,
            ],
            decision: refreshed.decision,
          ),
        );
      await workspace.catalogChanged();
      expect(workspace.comparison.single.locationId, "two");
      expect(workspace.canOpenComparison, isFalse);
      expect(workspace.isCompared(replacement), isFalse);
      expect(workspace.canCompare(replacement), isTrue);
    },
  );

  test(
    "a similar group keeps the pair until a member leaves the group",
    () async {
      final service = SimilarReviewFixture();
      final workspace = LibraryDuplicateWorkspace(
        exact: LibraryDuplicateReviewController(ReviewFixtureService()),
        similar: LibrarySimilarReviewController(service),
      );
      addTearDown(workspace.dispose);
      await workspace.showView(LibraryDuplicateView.similar);
      await workspace.openGroup(workspace.groupAt(0)!);
      workspace.toggleComparison(reviewAsset("one"));
      workspace.toggleComparison(reviewAsset("two"));
      await workspace.catalogChanged();
      expect(workspace.comparison.map((asset) => asset.locationId), [
        "one",
        "two",
      ]);
      service.members[0] = similarMember("three");
      await workspace.catalogChanged();
      expect(workspace.comparison.single.locationId, "two");
      await workspace.showView(LibraryDuplicateView.exact);
      expect(workspace.comparison, isEmpty);
    },
  );

  for (final fromMembers in [true, false]) {
    test(
      "returning from ${fromMembers ? 'members' : 'similar groups'} retains exact groups until revalidation completes",
      () async {
        final service = ReviewFixtureService();
        final workspace = LibraryDuplicateWorkspace(
          exact: LibraryDuplicateReviewController(service),
          similar: LibrarySimilarReviewController(SimilarReviewFixture()),
        );
        addTearDown(workspace.dispose);
        await workspace.showView(LibraryDuplicateView.exact);
        final published = workspace.exact.groupWindow.itemAt(0);
        if (fromMembers) {
          await workspace.openGroup(workspace.groupAt(0)!);
          workspace.toggleComparison(reviewAsset("one"));
          await workspace.catalogChanged();
        } else {
          await workspace.showView(LibraryDuplicateView.similar);
        }

        service.pendingGroups = Completer();
        final returning = workspace.showView(LibraryDuplicateView.exact);
        await Future<void>.delayed(Duration.zero);
        expect(service.loads, 2);
        expect(workspace.hasMembers, isFalse);
        expect(workspace.comparison, isEmpty);
        expect(workspace.hasLoadedContent, isTrue);
        expect(workspace.loading, isFalse);
        expect(workspace.exact.groupWindow.itemAt(0), same(published));

        service.pendingGroups!.complete(
          const LibraryDuplicateReviewPage(groups: [], totalGroups: 0),
        );
        await returning;
        expect(workspace.groupCount, 0);
        expect(workspace.hasLoadedContent, isFalse);
        expect(workspace.loadFailed, isFalse);
      },
    );
  }

  test(
    "explicit group refresh clears retained results and retries failed revalidation",
    () async {
      final service = ReviewFixtureService();
      final workspace = LibraryDuplicateWorkspace(
        exact: LibraryDuplicateReviewController(service),
        similar: LibrarySimilarReviewController(SimilarReviewFixture()),
      );
      addTearDown(workspace.dispose);
      await workspace.showView(LibraryDuplicateView.exact);
      await workspace.openGroup(workspace.groupAt(0)!);

      service.pendingGroups = Completer();
      final returning = workspace.showView(LibraryDuplicateView.exact);
      await Future<void>.delayed(Duration.zero);
      service.pendingGroups!.completeError(StateError("review unavailable"));
      await returning;
      expect(workspace.hasLoadedContent, isTrue);
      expect(workspace.loadFailed, isTrue);

      service.pendingGroups = Completer();
      final retry = workspace.refresh();
      expect(workspace.hasLoadedContent, isFalse);
      expect(workspace.loading, isTrue);
      expect(workspace.loadFailed, isFalse);
      service.pendingGroups!.complete(
        LibraryDuplicateReviewPage(groups: [service.entry], totalGroups: 1),
      );
      await retry;
      expect(workspace.groupCount, 1);
      expect(workspace.hasLoadedContent, isTrue);
      expect(workspace.loading, isFalse);
      expect(workspace.loadFailed, isFalse);
    },
  );

  test(
    "group viewport forwards a distant position to the review service",
    () async {
      final service = ReviewFixtureService();
      service.pendingGroups = Completer<LibraryDuplicateReviewPage>()
        ..complete(
          LibraryDuplicateReviewPage(
            groups: List.filled(64, service.entry),
            totalGroups: 12571,
            next: LibraryDuplicateGroupCursor(
              reviewGroup.digest,
              reviewGroup.byteLength,
            ),
          ),
        );
      service.seekResult = LibraryDuplicateReviewRange(
        startIndex: 12544,
        page: LibraryDuplicateReviewPage(
          groups: List.filled(27, service.entry),
          totalGroups: 12571,
        ),
      );
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      await controller.refresh();
      await controller.ensureRange(12561, 12571);
      expect(service.loads, 1);
      expect(service.groupSeeks, [12561]);
      expect(controller.itemCount, 12571);
      expect(controller.groupWindow.itemAt(12570)?.group, reviewGroup);
      expect(controller.loading, isFalse);
    },
  );

  test(
    "late list response cannot replace selected group or clear its loading owner",
    () async {
      final service = ReviewFixtureService()
        ..pendingGroups = Completer()
        ..pendingMembers = Completer();
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      final old = controller.refresh();
      final current = controller.showGroup(service.entry);
      service.pendingGroups!.complete(
        const LibraryDuplicateReviewPage(groups: [], totalGroups: 0),
      );
      await old;
      expect(controller.loading, isTrue);
      expect(controller.selected?.group, reviewGroup);
      service.pendingMembers!.complete(service.members);
      await current;
      expect(controller.members.locations, hasLength(2));
      expect(controller.loading, isFalse);
    },
  );

  test(
    "failed write retains the prior choice and a successful write retires an older read",
    () async {
      final service = ReviewFixtureService();
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      await controller.showGroup(service.entry);
      service.failSave = true;
      expect(await controller.prefer(reviewAsset("one")), isFalse);
      expect(controller.saveFailed, isTrue);
      expect(controller.members.decision.preferredLocationId, isNull);
      service.failSave = false;
      service.pendingSave = Completer();
      final write = controller.prefer(reviewAsset("one"));
      service.pendingMembers = Completer();
      final oldRead = controller.refresh();
      service.pendingSave!.complete(
        const LibraryDuplicateDecision(
          preferredLocationId: "one",
          preferredAssetId: "asset-one",
        ),
      );
      expect(await write, isTrue);
      service.pendingMembers!.complete(service.members);
      await oldRead;
      expect(controller.members.decision.preferredLocationId, "one");
      expect(controller.saveFailed, isFalse);
      expect(controller.saving, isFalse);
    },
  );

  test(
    "a completed write cannot replace the choice of a newly selected group",
    () async {
      final service = ReviewFixtureService();
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      await controller.showGroup(service.entry);
      service.pendingSave = Completer();
      final write = controller.prefer(reviewAsset("one"));
      final next = service.entry;
      await controller.showGroup(next);
      service.pendingSave!.complete(
        const LibraryDuplicateDecision(
          preferredLocationId: "old",
          preferredAssetId: "old-asset",
        ),
      );
      await write;
      expect(controller.selected, same(next));
      expect(controller.members.decision.preferredLocationId, isNull);
    },
  );

  test("ignore and restore keep the preferred copy", () async {
    final service = ReviewFixtureService();
    final controller = LibraryDuplicateReviewController(service);
    addTearDown(controller.dispose);
    await controller.showGroup(service.entry);
    await controller.prefer(reviewAsset("one"));
    await controller.setIgnored(true);
    await controller.showGroups();
    expect(controller.groups.groups, isEmpty);
    await controller.showGroups(ignoredGroups: true);
    expect(controller.groups.groups, hasLength(1));
    await controller.showGroup(controller.groups.groups.single);
    expect(controller.members.decision.prefers(reviewAsset("one")), isTrue);
    await controller.setIgnored(false);
    expect(controller.members.decision.preferredLocationId, "one");
  });

  test(
    "catalog publication reloads the visible range with fresh cursors",
    () async {
      final service = ReviewFixtureService()..nextLocationId = "boundary";
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      await controller.showGroup(service.entry);
      await controller.ensureRange(2, 4);
      await controller.catalogChanged();
      expect(service.memberCursors, [null, "boundary", null, "boundary"]);
      expect(controller.memberWindow.itemAt(2), isNotNull);
      await controller.ensureRange(0, 2);
      expect(service.memberCursors, [null, "boundary", null, "boundary"]);
    },
  );

  test(
    "saving keeps viewport loading from replacing its pending decision",
    () async {
      final service = ReviewFixtureService()..nextLocationId = "boundary";
      final controller = LibraryDuplicateReviewController(service);
      addTearDown(controller.dispose);
      await controller.showGroup(service.entry);
      service.pendingSave = Completer();
      final save = controller.prefer(reviewAsset("one"));
      await controller.ensureRange(2, 4);
      expect(service.memberCursors, [null]);
      service.pendingSave!.complete(
        const LibraryDuplicateDecision(
          preferredLocationId: "one",
          preferredAssetId: "asset-one",
        ),
      );
      expect(await save, isTrue);
      service.decision = const LibraryDuplicateDecision(
        preferredLocationId: "one",
        preferredAssetId: "asset-one",
      );
      await controller.ensureRange(2, 4);
      expect(service.memberCursors, [null, "boundary"]);
      expect(controller.members.decision.preferredLocationId, "one");
    },
  );

  testWidgets(
    "workspace visits retain exact groups while catalog publications revalidate them",
    (tester) async {
      tester.view.physicalSize = const Size(1100, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = ReviewFixtureService();
      final analysis = LibraryExactAnalysisController(_NoAnalysis());
      final library = ReviewFixtureLibrary();
      final container = ProviderContainer(
        overrides: applicationTestOverrides([
          libraryControllerProvider.overrideWith(() => library),
          libraryDuplicateReviewProvider.overrideWithValue(service),
          librarySimilarReviewProvider.overrideWithValue(
            SimilarReviewFixture(),
          ),
          libraryExactAnalysisControllerProvider.overrideWithValue(analysis),
        ]),
      );
      addTearDown(container.dispose);
      addTearDown(analysis.dispose);
      final navigation = container.read(
        libraryWorkbenchControllerProvider.notifier,
      );
      navigation.select(LibraryWorkspace.duplicates);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: LocalizedTestApp(
            home: Consumer(
              builder: (context, ref, child) => Scaffold(
                body: Visibility(
                  visible:
                      ref.watch(libraryWorkbenchControllerProvider) ==
                      LibraryWorkspace.duplicates,
                  maintainState: true,
                  child: const LibraryDuplicatesPage(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(service.loads, 1);
      expect(find.text("查看重复图片"), findsOneWidget);

      final replacement = Completer<LibraryDuplicateReviewPage>();
      service.pendingGroups = replacement;
      for (final destination in [
        LibraryWorkspace.gallery,
        LibraryWorkspace.albums,
      ]) {
        navigation.select(destination);
        await tester.pump();
        navigation.select(LibraryWorkspace.duplicates);
        await tester.pump();
        expect(service.loads, 1);
        expect(find.text("查看重复图片"), findsOneWidget);
      }

      service.pendingGroups = null;
      await tester.tap(find.text("查看重复图片"));
      await tester.pumpAndSettle();
      expect(find.text("two.png"), findsOneWidget);
      navigation.select(LibraryWorkspace.albums);
      await tester.pumpAndSettle();
      navigation.select(LibraryWorkspace.duplicates);
      await tester.pumpAndSettle();
      expect(service.loads, 2);
      expect(find.text("查看重复图片"), findsOneWidget);
      expect(find.text("two.png"), findsNothing);

      service.pendingGroups = replacement;
      navigation.select(LibraryWorkspace.albums);
      await tester.pump();
      library.publishCatalogRevision(BigInt.one);
      await tester.pump();
      expect(service.loads, 3);
      navigation.select(LibraryWorkspace.duplicates);
      await tester.pump();
      expect(service.loads, 3);
      expect(find.text("查看重复图片"), findsOneWidget);
      service.pendingGroups = null;
      replacement.complete(
        const LibraryDuplicateReviewPage(groups: [], totalGroups: 0),
      );
      await tester.pumpAndSettle();
      expect(service.loads, 3);
      expect(find.text("查看重复图片"), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "back during group entry retires the old grid and its pending member read",
    (tester) async {
      tester.view.physicalSize = const Size(1100, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<LibraryDuplicateReviewLocations>();
      final service = ReviewFixtureService()..pendingMembers = pending;
      final library = ReviewFixtureLibrary();
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            libraryControllerProvider.overrideWith(() => library),
            libraryDuplicateReviewProvider.overrideWithValue(service),
            librarySimilarReviewProvider.overrideWithValue(
              SimilarReviewFixture(),
            ),
          ]),
          child: const LocalizedTestApp(
            home: Scaffold(body: LibraryDuplicatesPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey("duplicate-card-one"));
      final back = find.byKey(const Key("duplicate-review-back"));
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 64));
      expect(service.memberCursors, [null]);
      expect(card, findsNothing);
      expect(library.demands, hasLength(1));
      await tester.tap(back);
      await tester.pump();
      pending.complete(service.members);
      await tester.pumpAndSettle();
      expect(back, findsNothing);
      expect(card.hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey("compare-select-two")), findsNothing);
      expect(library.demands.values.single, ["one"]);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(library.demands, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "review saves a preferred copy and moves ignored groups between the two lists",
    (tester) async {
      tester.view.physicalSize = const Size(1100, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = ReviewFixtureService();
      final analysis = LibraryExactAnalysisController(_NoAnalysis());
      final library = ReviewFixtureLibrary();
      final container = ProviderContainer(
        overrides: applicationTestOverrides([
          libraryControllerProvider.overrideWith(() => library),
          libraryDuplicateReviewProvider.overrideWithValue(service),
          librarySimilarReviewProvider.overrideWithValue(
            SimilarReviewFixture(),
          ),
          libraryExactAnalysisControllerProvider.overrideWithValue(analysis),
        ]),
      );
      addTearDown(container.dispose);
      addTearDown(analysis.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const LocalizedTestApp(
            home: Scaffold(body: LibraryDuplicatesPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        MediaQuery.sizeOf(tester.element(find.byType(LibraryDuplicatesPage))),
        const Size(1100, 850),
      );
      await tester.tap(find.text("查看重复图片"));
      await tester.pumpAndSettle();
      expect(find.text("one.png"), findsNWidgets(2));
      expect(find.text("two.png"), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey("prefer-two")))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey("prefer-one")));
      await tester.pumpAndSettle();
      expect(service.decision.preferredLocationId, "one");
      expect(library.refreshes, 1);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey("prefer-one")))
            .isSelected,
        isTrue,
      );
      await tester.tap(find.byKey(const ValueKey("duplicate-card-one")));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryImageViewer), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(LibraryImageViewer),
          matching: find.byType(LibraryViewerFade),
        ),
        findsOneWidget,
      );
      expect(find.byType(LibraryDuplicatesPage), findsNothing);
      expect(library.demands, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LibraryImageViewer>(find.byType(LibraryImageViewer))
            .asset
            .locationId,
        "two",
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryDuplicatesPage), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey("prefer-one")))
            .isSelected,
        isTrue,
      );
      await tester.tap(find.text("忽略此组"));
      await tester.pumpAndSettle();
      expect(service.decision.ignored, isTrue);
      expect(find.text("查看重复图片"), findsNothing);
      expect(find.text("恢复此组"), findsOneWidget);
      await tester.tap(find.byKey(const Key("duplicate-review-back")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("duplicate-view-ignored")));
      await tester.pumpAndSettle();
      await tester.tap(find.text("查看重复图片"));
      await tester.pumpAndSettle();
      expect(find.text("首选副本"), findsNothing);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey("prefer-one")))
            .isSelected,
        isTrue,
      );
      await tester.tap(find.text("恢复此组"));
      await tester.pumpAndSettle();
      expect(service.decision.ignored, isFalse);
      expect(service.decision.preferredLocationId, "one");
      await tester.pumpWidget(const SizedBox.shrink());
      expect(library.demands, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}

class _NoAnalysis implements LibraryExactDuplicates {
  @override
  Stream<LibraryExactAnalysisProgress> analyze(String runId) =>
      const Stream.empty();
  @override
  Future<void> cancel(String runId) async {}
  @override
  Future<LibraryDuplicateGroupPage> loadGroups(
    LibraryDuplicateGroupCursor? after,
  ) async => const LibraryDuplicateGroupPage(groups: []);
  @override
  Future<LibraryDuplicateLocationPage> loadLocations(
    LibraryDuplicateGroup group,
    String? after,
  ) async => const LibraryDuplicateLocationPage(locations: []);
}
