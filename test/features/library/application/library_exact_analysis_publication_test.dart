import "dart:async";

import "package:cedarflake_ame/features/library/application/library_exact_analysis_controller.dart";
import "package:cedarflake_ame/features/library/application/library_exact_analysis_publication.dart";
import "package:cedarflake_ame/features/library/application/library_query_update.dart";
import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/ports/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a foreground query can cover a deferred analysis result", (
    tester,
  ) async {
    final service = _Service();
    final analysis = LibraryExactAnalysisController(service);
    final catalog = _Catalog();
    var published = BigInt.zero;
    final requested = <BigInt>[];
    final publication = LibraryExactAnalysisPublication(
      analysis,
      catalog: catalog,
      readPublishedRevision: () => published,
      canRefresh: () => true,
      refresh: ({required catalogRevision}) async {
        requested.add(catalogRevision);
        return LibraryQueryUpdateOutcome.busy;
      },
    );
    addTearDown(analysis.dispose);
    addTearDown(publication.dispose);
    analysis.start();
    service.emit(LibraryExactAnalysisPhase.completed);
    await service.finish();
    await tester.pump();
    expect(publication.isPublishing, isTrue);
    expect(publication.hasFailure, isFalse);
    published = BigInt.two;
    await tester.pump(const Duration(seconds: 1));
    expect(publication.isPublishing, isFalse);
    expect(requested, [BigInt.one]);
    expect(catalog.loads, 1);
  });

  for (final disposeWhileWaiting in [false, true]) {
    testWidgets(
      "retirement waits for browsing admission; dispose=$disposeWhileWaiting",
      (tester) async {
        final service = _Service();
        final analysis = LibraryExactAnalysisController(service);
        var canBrowse = false;
        var refreshes = 0;
        final publication = LibraryExactAnalysisPublication(
          analysis,
          catalog: _Catalog(),
          readPublishedRevision: () => BigInt.zero,
          canRefresh: () => canBrowse,
          refresh: ({required catalogRevision}) async {
            refreshes += 1;
            return LibraryQueryUpdateOutcome.applied;
          },
        );
        analysis.start();
        service.emit(LibraryExactAnalysisPhase.completed);
        await service.finish();
        await tester.pump(const Duration(milliseconds: 500));
        expect(publication.isPublishing, isTrue);
        expect(publication.hasFailure, isFalse);
        expect(refreshes, 0);
        if (disposeWhileWaiting) publication.dispose();
        canBrowse = true;
        await tester.pump(const Duration(milliseconds: 250));
        expect(refreshes, disposeWhileWaiting ? 0 : 1);
        if (!disposeWhileWaiting) {
          expect(publication.isPublishing, isFalse);
          publication.dispose();
        }
        analysis.dispose();
      },
    );
  }

  test(
    "earlier listeners see pending publication at stream retirement",
    () async {
      final service = _Service();
      final analysis = LibraryExactAnalysisController(service);
      addTearDown(analysis.dispose);
      late LibraryExactAnalysisPublication publication;
      final observed = <bool>[];
      analysis.addListener(() {
        if (!analysis.isRunning) {
          observed.add(publication.isPublishing);
        }
      });
      final completion = Completer<LibraryQueryUpdateOutcome>();
      publication = LibraryExactAnalysisPublication(
        analysis,
        catalog: _Catalog(),
        readPublishedRevision: () => BigInt.zero,
        canRefresh: () => true,
        refresh: ({required catalogRevision}) => completion.future,
      );
      addTearDown(publication.dispose);
      analysis.start();
      service.emit(LibraryExactAnalysisPhase.completed);
      await service.finish();
      expect(observed, [true]);
      completion.complete(LibraryQueryUpdateOutcome.applied);
      await Future<void>.delayed(Duration.zero);
      expect(publication.isPublishing, isFalse);
    },
  );

  test(
    "completion waits for gallery publication and retains retryable failure",
    () async {
      final service = _Service();
      final analysis = LibraryExactAnalysisController(service);
      addTearDown(analysis.dispose);
      final first = Completer<LibraryQueryUpdateOutcome>();
      var attempts = 0;
      final publication = LibraryExactAnalysisPublication(
        analysis,
        catalog: _Catalog(),
        readPublishedRevision: () => BigInt.zero,
        canRefresh: () => true,
        refresh: ({required catalogRevision}) {
          attempts++;
          return attempts == 1
              ? first.future
              : Future.value(LibraryQueryUpdateOutcome.applied);
        },
      );
      addTearDown(publication.dispose);
      analysis.start();
      service.emit(LibraryExactAnalysisPhase.completed);
      await service.finish();
      await analysis.whenStopped;
      expect(publication.isPublishing, isTrue);
      first.complete(LibraryQueryUpdateOutcome.failed);
      await Future<void>.delayed(Duration.zero);
      expect(publication.isPublishing, isFalse);
      expect(publication.hasFailure, isTrue);
      publication.retry();
      await Future<void>.delayed(Duration.zero);
      expect(publication.hasFailure, isFalse);
      expect(attempts, 2);
    },
  );
  for (final phase in [
    LibraryExactAnalysisPhase.completed,
    LibraryExactAnalysisPhase.cancelled,
    LibraryExactAnalysisPhase.failed,
  ]) {
    test(
      "refreshes retained evidence once after stream retirement: $phase",
      () async {
        final service = _Service();
        final analysis = LibraryExactAnalysisController(service);
        addTearDown(analysis.dispose);
        var refreshes = 0;
        final refreshed = Completer<void>();
        final publication = LibraryExactAnalysisPublication(
          analysis,
          catalog: _Catalog(),
          readPublishedRevision: () => BigInt.zero,
          canRefresh: () => true,
          refresh: ({required catalogRevision}) async {
            refreshes += 1;
            refreshed.complete();
            return LibraryQueryUpdateOutcome.applied;
          },
        );
        addTearDown(publication.dispose);
        analysis.start();
        service.emit(phase);
        await Future<void>.delayed(Duration.zero);
        expect(refreshes, 0);
        await service.finish();
        await analysis.whenStopped;
        await refreshed.future;
        expect(refreshes, 1);
        await analysis.stop();
        expect(refreshes, 1);
      },
    );
  }

  test(
    "later completions coalesce behind the current gallery publication",
    () async {
      final service = _Service();
      final analysis = LibraryExactAnalysisController(service);
      addTearDown(analysis.dispose);
      final first = Completer<LibraryQueryUpdateOutcome>();
      var refreshes = 0;
      final publication = LibraryExactAnalysisPublication(
        analysis,
        catalog: _Catalog(),
        readPublishedRevision: () => BigInt.zero,
        canRefresh: () => true,
        refresh: ({required catalogRevision}) {
          refreshes += 1;
          return refreshes == 1
              ? first.future
              : Future.value(LibraryQueryUpdateOutcome.applied);
        },
      );
      addTearDown(publication.dispose);
      for (var run = 0; run < 3; run += 1) {
        analysis.start();
        service.emit(LibraryExactAnalysisPhase.completed);
        await service.finish();
        await analysis.whenStopped;
      }
      expect(refreshes, 1);
      first.complete(LibraryQueryUpdateOutcome.failed);
      await Future<void>.delayed(Duration.zero);
      expect(refreshes, 2);
    },
  );

  test("disposing retires queued and later analysis publications", () async {
    final service = _Service();
    final analysis = LibraryExactAnalysisController(service);
    addTearDown(analysis.dispose);
    final first = Completer<LibraryQueryUpdateOutcome>();
    var refreshes = 0;
    final publication = LibraryExactAnalysisPublication(
      analysis,
      catalog: _Catalog(),
      readPublishedRevision: () => BigInt.zero,
      canRefresh: () => true,
      refresh: ({required catalogRevision}) {
        refreshes += 1;
        return first.future;
      },
    );
    for (var run = 0; run < 2; run += 1) {
      analysis.start();
      service.emit(LibraryExactAnalysisPhase.completed);
      await service.finish();
      await analysis.whenStopped;
    }
    publication.dispose();
    first.complete(LibraryQueryUpdateOutcome.applied);
    await Future<void>.delayed(Duration.zero);
    analysis.start();
    service.emit(LibraryExactAnalysisPhase.completed);
    await service.finish();
    expect(refreshes, 1);
  });

  for (final covered in [true, false]) {
    test(
      "retirement refreshes only an uncovered catalog revision: $covered",
      () async {
        final service = _Service();
        final analysis = LibraryExactAnalysisController(service);
        addTearDown(analysis.dispose);
        final catalog = _Catalog();
        var refreshes = 0;
        final publication = LibraryExactAnalysisPublication(
          analysis,
          catalog: catalog,
          readPublishedRevision: () => covered ? BigInt.one : BigInt.zero,
          canRefresh: () => true,
          refresh: ({required catalogRevision}) async {
            refreshes++;
            return LibraryQueryUpdateOutcome.applied;
          },
        );
        addTearDown(publication.dispose);

        analysis.start();
        service.emit(LibraryExactAnalysisPhase.completed);
        await service.finish();
        await Future<void>.delayed(Duration.zero);

        expect(catalog.loads, 1);
        expect(refreshes, covered ? 0 : 1);
        expect(publication.isPublishing, isFalse);
        expect(publication.hasFailure, isFalse);
      },
    );
  }

  test(
    "synchronization can cover the retirement while its revision read waits",
    () async {
      final service = _Service();
      final analysis = LibraryExactAnalysisController(service);
      addTearDown(analysis.dispose);
      final probe = Completer<LibrarySnapshot>();
      final catalog = _Catalog()..read = () => probe.future;
      var published = BigInt.zero;
      var refreshes = 0;
      final publication = LibraryExactAnalysisPublication(
        analysis,
        catalog: catalog,
        readPublishedRevision: () => published,
        canRefresh: () => true,
        refresh: ({required catalogRevision}) async {
          refreshes++;
          return LibraryQueryUpdateOutcome.applied;
        },
      );
      addTearDown(publication.dispose);

      analysis.start();
      service.emit(LibraryExactAnalysisPhase.completed);
      await service.finish();
      expect(publication.isPublishing, isTrue);
      expect(catalog.loads, 1);
      published = BigInt.two;
      probe.complete(_snapshot(BigInt.one));
      await Future<void>.delayed(Duration.zero);

      expect(refreshes, 0);
      expect(publication.isPublishing, isFalse);
      expect(publication.hasFailure, isFalse);
    },
  );

  for (final disposeBeforeCompletion in [false, true]) {
    test(
      "failed revision reads remain retryable without late publication: dispose=$disposeBeforeCompletion",
      () async {
        final service = _Service();
        final analysis = LibraryExactAnalysisController(service);
        addTearDown(analysis.dispose);
        final probe = Completer<LibrarySnapshot>();
        final catalog = _Catalog()..read = () => probe.future;
        var refreshes = 0;
        final publication = LibraryExactAnalysisPublication(
          analysis,
          catalog: catalog,
          readPublishedRevision: () => BigInt.zero,
          canRefresh: () => true,
          refresh: ({required catalogRevision}) async {
            refreshes++;
            return LibraryQueryUpdateOutcome.applied;
          },
        );
        if (!disposeBeforeCompletion) addTearDown(publication.dispose);

        analysis.start();
        service.emit(LibraryExactAnalysisPhase.completed);
        await service.finish();
        if (disposeBeforeCompletion) publication.dispose();
        probe.completeError(
          const LibraryCatalogFailure(
            code: "catalog_busy",
            message: "Retry the read",
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(refreshes, 0);
        if (disposeBeforeCompletion) {
          publication.retry();
          expect(catalog.loads, 1);
        } else {
          expect(publication.isPublishing, isFalse);
          expect(publication.hasFailure, isTrue);
          catalog.read = null;
          publication.retry();
          await Future<void>.delayed(Duration.zero);
          expect(catalog.loads, 2);
          expect(refreshes, 1);
          expect(publication.hasFailure, isFalse);
        }
      },
    );
  }

  test(
    "disposing during a successful revision read prevents refresh",
    () async {
      final service = _Service();
      final analysis = LibraryExactAnalysisController(service);
      addTearDown(analysis.dispose);
      final probe = Completer<LibrarySnapshot>();
      final catalog = _Catalog()..read = () => probe.future;
      var refreshes = 0;
      final publication = LibraryExactAnalysisPublication(
        analysis,
        catalog: catalog,
        readPublishedRevision: () => BigInt.zero,
        canRefresh: () => true,
        refresh: ({required catalogRevision}) async {
          refreshes++;
          return LibraryQueryUpdateOutcome.applied;
        },
      );

      analysis.start();
      service.emit(LibraryExactAnalysisPhase.completed);
      await service.finish();
      publication.dispose();
      probe.complete(_snapshot(BigInt.one));
      await Future<void>.delayed(Duration.zero);

      expect(refreshes, 0);
    },
  );
}

LibrarySnapshot _snapshot(BigInt revision) => LibrarySnapshot(
  catalogPath: "fixture",
  revision: revision,
  queryId: "revision-probe",
  roots: const [],
  assets: const [],
);

class _Catalog extends Fake implements LibraryCatalog {
  Future<LibrarySnapshot> Function()? read;
  var loads = 0;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) {
    loads++;
    expectSync(maxItems, 1);
    expectSync(query, const LibraryGalleryQuery());
    expectSync(after, isNull);
    expectSync(before, isNull);
    return read?.call() ?? Future.value(_snapshot(BigInt.one));
  }
}

class _Service implements LibraryExactDuplicates {
  late StreamController<LibraryExactAnalysisProgress> _stream;
  late String _runId;

  @override
  Stream<LibraryExactAnalysisProgress> analyze(String runId) {
    final stream = StreamController<LibraryExactAnalysisProgress>.broadcast();
    stream.onCancel = () => unawaited(stream.close());
    _stream = stream;
    _runId = runId;
    return stream.stream;
  }

  void emit(LibraryExactAnalysisPhase phase) => _stream.add(
    LibraryExactAnalysisProgress(
      runId: _runId,
      phase: phase,
      checkedFiles: 0,
      fingerprintedFiles: 0,
      skippedFiles: 0,
    ),
  );

  Future<void> finish() => _stream.close();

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
