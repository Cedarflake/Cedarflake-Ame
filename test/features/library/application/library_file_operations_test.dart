import "dart:async";

import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_file_publication.dart";
import "package:cedarflake_ame/features/library/application/library_file_selection.dart";
import "package:cedarflake_ame/features/library/application/library_file_selection_scope.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization_batch.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/file_operations_fixture.dart";
import "../support/library_organization_fixture.dart";

void main() {
  final selection = singlePhotoSelection();

  test(
    "merged gallery deletion expands groups while file actions retain locations",
    () {
      final gallery = LibraryOrganizationSelection(
        query: const LibraryGalleryQuery(
          duplicateMode: LibraryGalleryDuplicateMode.merged,
        ),
        catalogRevision: BigInt.one,
        allMatching: false,
        assetIds: ["asset"],
      );
      for (final action in LibraryFileAction.values) {
        final result = selectGalleryFilesForAction(
          action: action,
          selection: gallery,
          location: selection.locations.single,
        );
        if (action == LibraryFileAction.recycle ||
            action == LibraryFileAction.deletePermanently) {
          expect(result, isA<LibraryFileGroupsInGallery>());
        } else {
          expect(
            (result as LibraryFilesAtLocations).locations,
            selection.locations,
          );
        }
      }
      expect(
        selectGalleryFilesForAction(
          action: LibraryFileAction.recycle,
          selection: gallery,
        ),
        isA<LibraryFileGroupsInGallery>(),
      );
    },
  );

  test(
    "shutdown joins the native worker and gallery before exposing completion",
    () async {
      final backend = FileOperationsFixture();
      backend.task.result = const LibraryFileProgress(
        phase: LibraryFileTaskPhase.finished,
        total: 1,
        processed: 1,
        published: 1,
      );
      final released = Completer<void>();
      final refreshed = Completer<bool>();
      backend.task.closing = released.future;
      final container = ProviderContainer(
        overrides: [
          libraryFileOperationsProvider.overrideWithValue(backend),
          libraryControllerProvider.overrideWith(
            OrganizationLibraryFixture.new,
          ),
        ],
      );
      final library =
          container.read(libraryControllerProvider.notifier)
              as OrganizationLibraryFixture;
      library.pendingRefresh = refreshed;
      final actions = container.read(libraryFileActionsProvider.notifier);
      final running = actions.execute(
        LibraryFileSelectionSession(backend, selection),
        const LibraryFileCommand(LibraryFileAction.recycle),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(libraryFileActionsProvider).busy, isTrue);
      var closed = false;
      final closing = actions.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(backend.task.cancelled, isTrue);
      expect(closed, isFalse);
      released.complete();
      await Future<void>.delayed(Duration.zero);
      expect(container.read(libraryFileActionsProvider).busy, isTrue);
      expect(library.refreshes, 1);
      expect(closed, isFalse);
      refreshed.complete(true);
      final result = await running;
      expect(result?.phase, LibraryFileTaskPhase.finished);
      await closing;
      expect(
        container.read(libraryFileActionsProvider).progress!.isFinished,
        isTrue,
      );
      container.dispose();
    },
  );

  testWidgets(
    "rapid file results share publication and wait for the final gallery",
    (tester) async {
      final reads = <Completer<void>>[];
      final publication = LibraryFilePublication(() {
        final read = Completer<void>();
        reads.add(read);
        return read.future;
      });
      LibraryFileProgress progress(int count, {bool finished = false}) =>
          LibraryFileProgress(
            phase: finished
                ? LibraryFileTaskPhase.finished
                : LibraryFileTaskPhase.running,
            total: 3,
            processed: count,
            published: count,
          );
      publication.observe(progress(1));
      publication.observe(progress(2));
      expect(reads, isEmpty);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 510)),
      );
      publication.observe(progress(2));
      expect(reads, hasLength(1));
      publication.observe(progress(3, finished: true));
      var finished = false;
      final completion = publication.finish().then((_) => finished = true);
      await tester.pump();
      expect(finished, isFalse);
      reads.first.complete();
      await tester.pump();
      expect(reads, hasLength(2));
      expect(finished, isFalse);
      reads.last.complete();
      await completion;
      await publication.close();
      expect(finished, isTrue);
    },
  );

  test("selection retires once even when worker shutdown fails", () async {
    final backend = FileOperationsFixture();
    final draft = FileSelectionDraftFixture(backend);
    backend.opening = Future.value(draft);
    final released = Completer<void>();
    backend.task.closing = released.future;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final actions = container.read(libraryFileActionsProvider.notifier);
    final session = LibraryFileSelectionSession(backend, selection);
    final running = actions.execute(
      session,
      const LibraryFileCommand(LibraryFileAction.recycle),
    );
    await Future<void>.delayed(Duration.zero);
    released.completeError(
      const LibraryFileFailure("worker_close", "Lost receipt"),
    );
    final result = await running;
    expect(result?.failure?.code, "worker_close");
    expect(result?.processed, 1);
    expect(draft.closeCount, 1);
    expect(backend.commands, hasLength(1));
  });

  test(
    "a rejected cancellation cannot strand its prepared selection",
    () async {
      final backend = FileOperationsFixture();
      final draft = FileSelectionDraftFixture(backend)..failCancel = true;
      backend.opening = Future.value(draft);
      final session = LibraryFileSelectionSession(backend, selection);
      await session.prepare();
      await expectLater(session.close(), throwsA(isA<LibraryFileFailure>()));
      expect(draft.closeCount, 1);
      expect(backend.commands, isEmpty);
    },
  );

  test("a worker close failure remains actionable after stopping", () async {
    final backend = FileOperationsFixture();
    final released = Completer<void>();
    backend.task.closing = released.future;
    final container = ProviderContainer(
      overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
    );
    final actions = container.read(libraryFileActionsProvider.notifier);
    final running = actions.recover([BigInt.one]);
    await Future<void>.delayed(Duration.zero);
    await actions.cancel();
    released.completeError(
      const LibraryFileFailure(
        "file_operation_worker_failed",
        "Receipt unavailable",
      ),
    );
    await running;
    final progress = container.read(libraryFileActionsProvider).progress!;
    expect(progress.phase, LibraryFileTaskPhase.needsAttention);
    expect(progress.failure?.code, "file_operation_worker_failed");
    expect(progress.processed, 1);
    container.dispose();
  });

  test(
    "closing a selection retires a late bridge handle without starting files",
    () async {
      final backend = FileOperationsFixture();
      final opened = Completer<LibraryFileSelectionDraft>();
      backend.opening = opened.future;
      final session = LibraryFileSelectionSession(backend, selection);
      final result = session.execute(
        "cancelled",
        const LibraryFileCommand(LibraryFileAction.recycle),
      );
      final failure = expectLater(result, throwsA(isA<LibraryFileFailure>()));
      final closing = session.close();
      final draft = FileSelectionDraftFixture(backend);
      opened.complete(draft);
      await failure;
      await closing;
      expect(draft.closeCount, 1);
      expect(backend.commands, isEmpty);
    },
  );

  test("a late cancellation stays with the batch that requested it", () async {
    final first = FileOperationsFixture();
    final retired = Completer<void>();
    final cancelled = Completer<void>();
    first.task.closing = retired.future;
    first.task.cancelling = cancelled.future;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final actions = container.read(libraryFileActionsProvider.notifier);
    const command = LibraryFileCommand(LibraryFileAction.recycle);
    final running = actions.execute(
      LibraryFileSelectionSession(first, selection),
      command,
    );
    await Future<void>.delayed(Duration.zero);
    final cancellation = actions.cancel();
    expect(first.task.cancelled, isTrue);
    retired.complete();
    await running;

    final second = FileOperationsFixture();
    final opened = Completer<LibraryFileSelectionDraft>();
    second.opening = opened.future;
    final next = actions.execute(
      LibraryFileSelectionSession(second, selection),
      command,
    );
    cancelled.complete();
    await cancellation;
    opened.complete(FileSelectionDraftFixture(second));
    expect((await next)?.phase, LibraryFileTaskPhase.finished);
    expect(second.commands, [command]);
  });
}
