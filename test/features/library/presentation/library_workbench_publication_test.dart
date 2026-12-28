import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_synchronization.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/domain/library_synchronization_models.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_workbench_selection.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_wall.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_source_navigation_tile.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/inert_library_synchronization.dart";
import "support/library_screen_fixture.dart";

void main() {
  testWidgets(
    "source progress updates the sidebar without rebuilding the photo wall",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final synchronization = _SourceProgress();
      addTearDown(synchronization.dispose);
      final initial = populatedScreenState(totalItems: 1);
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initial),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pumpAndSettle();
      final wall = find.byType(LibraryGalleryWall);
      final previous = tester.widget<LibraryGalleryWall>(wall);
      final position = galleryScrollPosition(tester);
      final root = initial.roots.single;
      final progress = LibraryRootSynchronizationStatus(
        rootId: root.id,
        rootGeneration: BigInt.one,
        availability: root.availability,
        freshness: LibraryCatalogFreshness.updating,
        freshnessCause: LibraryCatalogFreshnessCause.pendingChanges,
        continuity: LibraryContinuityState.catchingUp,
        phase: LibrarySynchronizationPhase.inventoryComparison,
        phaseStartedAt: DateTime.utc(2026),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.one,
        retryWaitCount: BigInt.zero,
        freshnessUnknownCount: BigInt.zero,
      );
      synchronization.events.add(
        LibrarySynchronizationSnapshot(
          isRunning: true,
          catalogRevision: initial.catalogRevision!,
          appliedMutationCount: 0,
          roots: {root.id: progress},
        ),
      );
      await tester.pumpAndSettle();
      final source = tester.widget<LibrarySourceNavigationTile>(
        find.byType(LibrarySourceNavigationTile),
      );
      expect(source.synchronizationStatus, progress);
      expect(tester.widget<LibraryGalleryWall>(wall), same(previous));
      expect(galleryScrollPosition(tester), same(position));
      final container = ProviderScope.containerOf(tester.element(wall));
      final controller = container.read(libraryControllerProvider.notifier);
      const importing = LibraryPrimaryScanSnapshot(
        taskKind: LibraryTaskKind.import,
        scanId: "incoming",
        rootPath: r"C:\Fixture\Incoming",
        displayRootPath: r"C:\Fixture\Incoming",
        status: LibraryStatus.scanning,
      );
      controller.publishPrimaryScan(importing);
      await tester.pump();
      final importingWall = tester.widget<LibraryGalleryWall>(wall);
      for (final count in [1, 57, 173]) {
        controller.publishPrimaryScan(
          importing.copyWith(visitedEntries: count, stagedAssetCount: count),
        );
        await tester.pump();
        expect(controller.libraryState.stagedAssetCount, count);
        expect(tester.widget<LibraryGalleryWall>(wall), same(importingWall));
        expect(galleryScrollPosition(tester), same(position));
      }
      controller.publishPrimaryScan(
        importing.copyWith(status: LibraryStatus.paused),
      );
      await tester.pump();
      expect(
        tester.widget<LibraryGalleryWall>(wall),
        isNot(same(importingWall)),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(synchronization.events.hasListener, isFalse);
    },
  );

  test(
    "a suspended selection stays retired when its save finishes elsewhere",
    () {
      final review = populatedScreenState(totalItems: 2);
      final quality = review.copyWith(queryId: "quality");
      final selection = LibraryWorkbenchSelection(review);
      addTearDown(selection.dispose);
      final item = review.assets.single.selectionId;
      selection.toggle(item, totalItems: 2);
      final submitted = selection.current;
      selection.observe(
        librarySelectionScope(review.copyWith(catalogRevision: BigInt.two)),
      );
      final suspended = selection.current;
      selection.observe(librarySelectionScope(quality));
      selection.toggle(item, totalItems: 2);
      selection.committed(submitted, librarySelectionScope(review));
      expect(selection.current.contains(item), isTrue);

      selection.observe(librarySelectionScope(review));
      selection.restore(suspended, selecting: true);
      expect(selection.isSelecting, isFalse);
      expect(selection.current.isEmpty, isTrue);
      selection.toggle(item, totalItems: 2);
      final newer = selection.current;
      selection.observe(librarySelectionScope(quality));
      selection.observe(librarySelectionScope(review));
      selection.restore(newer, selecting: true);
      expect(selection.current.contains(item), isTrue);
    },
  );

  test("late selection actions cannot widen or clear a newer choice", () {
    final before = populatedScreenState(totalItems: 2);
    final after = before.copyWith(catalogRevision: BigInt.two);
    final selection = LibraryWorkbenchSelection(before);
    addTearDown(selection.dispose);
    final first = before.assets.single.selectionId;
    selection.toggle(first, totalItems: 2);
    final submitted = selection.current;
    selection.observe(librarySelectionScope(after));
    selection.selectAll(before);
    expect(selection.current.isAllMatching, isFalse);
    expect(selection.current.includedAssetIds, {first});
    selection.clear();
    selection.toggle(first, totalItems: 2);
    selection.committed(submitted, librarySelectionScope(before));
    expect(selection.current.includedAssetIds, {first});

    final current = selection.current;
    selection.observe(
      librarySelectionScope(after.copyWith(catalogRevision: BigInt.from(3))),
    );
    selection.committed(current, librarySelectionScope(after));
    expect(selection.current.isEmpty, isTrue);
    expect(selection.isSelecting, isFalse);
  });
}

class _SourceProgress extends InertLibrarySynchronization {
  final events = StreamController<LibrarySynchronizationSnapshot>.broadcast(
    sync: true,
  );

  @override
  Stream<LibrarySynchronizationSnapshot> watch() => events.stream;

  @override
  Future<void> dispose() => events.close();
}
