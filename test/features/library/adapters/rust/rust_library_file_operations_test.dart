import "dart:async";

import "package:cedarflake_ame/features/library/adapters/rust/rust_library_file_mapping.dart";
import "package:cedarflake_ame/features/library/adapters/rust/rust_library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/src/rust/api/file_operations.dart" as native;
import "package:cedarflake_ame/src/rust/domain/file_operation_task.dart"
    as native;
import "package:cedarflake_ame/src/rust/domain/file_operations.dart" as native;
import "package:cedarflake_ame/src/rust/frb_generated.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_rust_bridge/flutter_rust_bridge.dart" show Uint64List;
import "package:flutter_test/flutter_test.dart";

void main() {
  late _Api api;
  late _Platform platform;
  late ProviderContainer container;
  late LibraryFileActions actions;

  setUp(() {
    api = _Api();
    platform = _Platform();
    RustLib.initMock(api: api);
    container = ProviderContainer(
      overrides: [
        libraryFileOperationsProvider.overrideWithValue(
          RustLibraryFileOperations(
            platform,
            () => throw StateError("Recovery has no export report"),
          ),
        ),
      ],
    );
    actions = container.read(libraryFileActionsProvider.notifier);
  });

  tearDown(() async {
    await actions.close();
    container.dispose();
    RustLib.dispose();
  });

  test("only explicit metadata updates can target the original", () {
    for (final privacy in [false, true]) {
      final action = privacy
          ? LibraryFileAction.removePrivateMetadata
          : LibraryFileAction.editMetadata;
      final edit = privacy
          ? const LibraryMetadataEdit.removePrivate()
          : const LibraryMetadataEdit.fields(artist: "Ame");
      final copy = LibraryFileCommand(action, metadataEdit: edit);
      expect(fileActionToRust(copy), native.FileAction.copy);
      final update = LibraryFileCommand(
        action,
        metadataEdit: edit,
        updateOriginal: true,
      );
      expect(fileActionToRust(update), native.FileAction.updateMetadata);
      expect(metadataEditToRust(update)!.stripPrivate, privacy);
      expect(
        () => metadataEditToRust(
          LibraryFileCommand(
            action,
            directory: "other",
            metadataEdit: edit,
            updateOriginal: true,
          ),
        ),
        throwsA(isA<LibraryFileFailure>()),
      );
    }
    expect(
      () => metadataEditToRust(
        const LibraryFileCommand(LibraryFileAction.copy, updateOriginal: true),
      ),
      throwsA(isA<LibraryFileFailure>()),
    );
  });

  for (final closing in [false, true]) {
    test(
      "${closing ? 'closing' : 'cancelling'} during window lookup prevents move recovery submission",
      () async {
        final recovery = actions.recover([BigInt.one], continueMove: true);
        await platform.requested.future;

        final stopping = closing ? actions.close() : actions.cancel();
        platform.window.complete(BigInt.from(7));
        await stopping;
        await recovery;

        expect(api.submissions, isEmpty);
        final progress = container.read(libraryFileActionsProvider).progress!;
        expect(progress.phase, LibraryFileTaskPhase.cancelled);
        expect(progress.failure, isNull);
      },
    );
  }

  test(
    "admitted move recovery preserves arguments and retires its handle",
    () async {
      final ids = [BigInt.one, BigInt.from(8)];
      final recovery = actions.recover(ids, continueMove: true);
      await platform.requested.future;
      platform.window.complete(BigInt.from(7));
      await recovery;

      expect(api.submissions, [ids]);
      expect(api.continueMove, isTrue);
      expect(api.ownerWindow, BigInt.from(7));
      expect(api.task.closed, isTrue);
      expect(api.task.disposed, isTrue);
      expect(
        container.read(libraryFileActionsProvider).progress!.phase,
        LibraryFileTaskPhase.finished,
      );
    },
  );
}

class _Platform implements LibraryFileOperationPlatform {
  final requested = Completer<void>();
  final window = Completer<BigInt>();

  @override
  Future<BigInt> ownerWindow() {
    requested.complete();
    return window.future;
  }

  @override
  Future<void> openRecycleBin() => throw UnimplementedError();
}

class _Api implements RustLibApi {
  final submissions = <List<BigInt>>[];
  final task = _Task();
  bool? continueMove;
  BigInt? ownerWindow;

  @override
  Future<native.FileActionTask> crateApiFileOperationsRecoverFileOperations({
    required Uint64List ids,
    required bool continueCopiedMove,
    BigInt? ownerWindow,
  }) async {
    submissions.add(ids.toList());
    continueMove = continueCopiedMove;
    this.ownerWindow = ownerWindow;
    return task;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Task implements native.FileActionTask {
  bool closed = false;
  bool disposed = false;

  @override
  Future<void> cancel() async {}

  @override
  Future<void> close() async => closed = true;

  @override
  void dispose() => disposed = true;

  @override
  Future<native.FileOperationTaskProgress> progress() async =>
      native.FileOperationTaskProgress(
        kind: native.FileOperationTaskKind.continueCopiedMove,
        phase: native.FileOperationTaskPhase.finished,
        totalItems: BigInt.one,
        processedItems: BigInt.one,
        publishedItems: BigInt.zero,
        failedItems: BigInt.zero,
        cancelledItems: BigInt.zero,
        skippedItems: BigInt.zero,
        copiedBytes: BigInt.zero,
        totalBytes: BigInt.zero,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
