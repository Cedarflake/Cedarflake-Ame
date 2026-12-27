import "dart:async";

import "package:cedarflake_ame/features/library/application/library_analysis_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_analysis_workers.dart";
import "package:cedarflake_ame/features/library/application/library_classification_lifecycle.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_exact_analysis_scheduler.dart";
import "package:cedarflake_ame/features/library/application/library_synchronization.dart";
import "package:cedarflake_ame/features/library/application/library_update_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/domain/library_synchronization_models.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/inert_library_synchronization.dart";

void main() {
  test(
    "progress and gallery catch-up never replay committed analysis work",
    () {
      final library = _Library();
      final updates = _Updates();
      final synchronization = _Synchronization();
      final container = ProviderContainer(
        overrides: [
          libraryControllerProvider.overrideWith(() => library),
          libraryUpdateControllerProvider.overrideWith(() => updates),
          librarySynchronizationProvider.overrideWithValue(synchronization),
        ],
      );
      final exact = _Exact();
      final classification = _Classification();
      final workers = LibraryAnalysisWorkers(
        exact: exact,
        similar: null,
        classification: classification,
      );
      addTearDown(synchronization.dispose);
      addTearDown(container.dispose);
      addTearDown(workers.dispose);
      final work = <LibraryAnalysisWork>[];
      container.listen(
        libraryAnalysisCatalogProvider,
        workers.accept,
        fireImmediately: true,
      );
      container.listen(
        libraryAnalysisCatalogProvider.select((inputs) => inputs.work),
        (_, next) => work.add(next),
        fireImmediately: true,
      );

      for (var count = 1; count <= 100; count++) {
        library.scan(count);
        synchronization.report(1, pending: count);
      }
      expect(work, [
        (revision: BigInt.one, isBusy: false),
        (revision: BigInt.one, isBusy: true),
      ]);
      expect(exact.inputs, hasLength(2));
      expect(classification.generations, [null, null, BigInt.one]);

      synchronization.report(2);
      expect(work.last, (revision: BigInt.two, isBusy: true));
      library.finish(2);
      expect(work.last, (revision: BigInt.two, isBusy: false));
      expect(work, hasLength(4));
      expect(exact.inputs, hasLength(4));

      for (var count = 1; count <= 100; count++) {
        updates.report(count);
      }
      expect(work.last, (revision: BigInt.two, isBusy: true));
      updates.report(100, done: true);
      expect(work.last, (revision: BigInt.two, isBusy: false));
      expect(work, hasLength(6));

      synchronization.report(2, generation: 2);
      synchronization.report(1, offline: true);
      expect(classification.generations.last, BigInt.two);
      expect(exact.inputs, hasLength(6));
      synchronization.report(2, generation: 2, offline: true);
      expect(classification.generations.last, isNull);
      expect(exact.inputs.last, LibraryRootAvailability.offline);
      expect(work, hasLength(6));
    },
  );

  testWidgets("a drag signals immediate and trailing activity until disposal", (
    tester,
  ) async {
    final classification = _Classification();
    final workers = LibraryAnalysisWorkers(
      exact: null,
      similar: null,
      classification: classification,
    );
    for (var event = 0; event < 100; event++) {
      workers.browsingActivity();
    }
    expect(classification.activity, 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(classification.activity, 2);
    workers.browsingActivity();
    workers.dispose();
    await tester.pump(const Duration(seconds: 1));
    expect(classification.activity, 2);
  });
}

const _root = LibraryRoot(
  id: "a",
  path: "fixture",
  displayPath: "fixture",
  createdUnixMs: 1,
  assetCount: 2,
  issueCount: 0,
  activeScanId: "published",
  availability: LibraryRootAvailability.available,
);

class _Library extends LibraryController {
  @override
  LibraryState build() =>
      LibraryState(roots: const [_root], catalogRevision: BigInt.one);

  void scan(int count) {
    state = state.copyWith(
      status: LibraryStatus.scanning,
      visitedEntries: count,
    );
  }

  void finish(int revision) {
    state = state.copyWith(
      roots: [_root],
      status: LibraryStatus.completed,
      catalogRevision: BigInt.from(revision),
    );
  }
}

class _Updates extends LibraryUpdateController {
  @override
  LibraryUpdateState build() => const LibraryUpdateState();

  void report(int count, {bool done = false}) {
    state = state.withTask(
      LibraryRootUpdateTask(
        root: _root,
        scanId: "new",
        phase: done
            ? LibraryRootUpdatePhase.completed
            : LibraryRootUpdatePhase.discovering,
        visitedEntries: count,
      ),
    );
  }
}

class _Synchronization extends InertLibrarySynchronization {
  final _events = StreamController<LibrarySynchronizationSnapshot>.broadcast(
    sync: true,
  );

  @override
  Stream<LibrarySynchronizationSnapshot> watch() => _events.stream;

  void report(
    int revision, {
    int pending = 0,
    int generation = 1,
    bool offline = false,
  }) {
    final root = LibraryRootSynchronizationStatus(
      rootId: _root.id,
      rootGeneration: BigInt.from(generation),
      availability: offline
          ? LibraryRootAvailability.offline
          : LibraryRootAvailability.available,
      freshness: LibraryCatalogFreshness.updating,
      freshnessCause: LibraryCatalogFreshnessCause.pendingChanges,
      continuity: LibraryContinuityState.catchingUp,
      phase: LibrarySynchronizationPhase.queuePublication,
      phaseStartedAt: DateTime.utc(2026),
      sourceStatus: LibraryChangeSourceStatus.healthy,
      pendingChangeCount: BigInt.from(pending),
      retryWaitCount: BigInt.zero,
      freshnessUnknownCount: BigInt.zero,
    );
    _events.add(
      LibrarySynchronizationSnapshot(
        isRunning: true,
        catalogRevision: BigInt.from(revision),
        appliedMutationCount: 0,
        roots: {root.rootId: root},
      ),
    );
  }

  @override
  Future<void> dispose() async {
    expect(_events.hasListener, isFalse);
    await _events.close();
  }
}

class _Exact extends Fake implements LibraryExactAnalysisScheduler {
  final inputs = <LibraryRootAvailability?>[];

  @override
  void updateCatalog({
    required BigInt? revision,
    required Map<String, LibraryRootAvailability> roots,
    required bool isBusy,
  }) => inputs.add(roots[_root.id]);
}

class _Classification extends Fake implements LibraryClassificationLifecycle {
  final generations = <BigInt?>[];
  int activity = 0;

  @override
  void updateCatalog({
    required BigInt revision,
    required Map<String, BigInt> availableRoots,
    required bool isBusy,
  }) => generations.add(availableRoots[_root.id]);

  @override
  void browsingActivity() => activity++;
}
