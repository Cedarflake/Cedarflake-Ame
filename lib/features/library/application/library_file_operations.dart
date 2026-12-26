import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_file_operations.dart";
import "library_file_publication.dart";
import "library_file_selection.dart";
import "library_file_start.dart";
import "library_identifiers.dart";
import "library_organization_publication.dart";
import "ports/library_file_operations.dart";

final libraryFileOperationsProvider = Provider<LibraryFileOperations>((ref) {
  throw StateError("LibraryFileOperations must be bound during startup");
});

class LibraryFileActivity {
  const LibraryFileActivity({
    this.action,
    this.progress,
    this.stopping = false,
    this.purpose = LibraryFileActivityPurpose.action,
  });
  final LibraryFileAction? action;
  final LibraryFileProgress? progress;
  final bool stopping;
  final LibraryFileActivityPurpose purpose;
  bool get busy => progress != null && !progress!.isFinished;
}

enum LibraryFileActivityPurpose { action, recovery, report }

final libraryFileActionsProvider =
    NotifierProvider<LibraryFileActions, LibraryFileActivity>(
      LibraryFileActions.new,
    );

class LibraryFileActions extends Notifier<LibraryFileActivity> {
  LibraryFileSelectionSession? _selection;
  LibraryFileTask? _task;
  LibraryFileStartControl? _startControl;
  Future<void>? _running;
  bool _closing = false;
  bool _disposed = false;
  bool _stopping = false;

  @override
  LibraryFileActivity build() {
    ref.onDispose(() {
      _disposed = true;
      unawaited(close());
    });
    return const LibraryFileActivity();
  }

  Future<LibraryFileProgress?> execute(
    LibraryFileSelectionSession selection,
    LibraryFileCommand command,
  ) {
    if (_closing || _running != null) {
      return selection.close().then((_) => null);
    }
    _selection = selection;
    _stopping = false;
    state = LibraryFileActivity(
      action: command.action,
      progress: const LibraryFileProgress(
        phase: LibraryFileTaskPhase.preparing,
      ),
    );
    final running = _run(
      () => selection.execute(newLibraryOperationId(), command),
    );
    _running = running;
    return running;
  }

  Future<void> recover(List<BigInt> ids, {bool continueMove = false}) =>
      _startExisting(
        LibraryFileActivityPurpose.recovery,
        (admission) => ref
            .read(libraryFileOperationsProvider)
            .recover(ids, continueMove: continueMove, admission: admission),
      );

  Future<void> writeReport(String batchId) => _startExisting(
    LibraryFileActivityPurpose.report,
    (_) => ref.read(libraryFileOperationsProvider).writeReport(batchId),
  );

  Future<void> _startExisting(
    LibraryFileActivityPurpose purpose,
    Future<LibraryFileTask> Function(LibraryFileStartAdmission) start,
  ) {
    if (_closing || _running != null) return Future.value();
    final control = _startControl = LibraryFileStartControl();
    _stopping = false;
    state = LibraryFileActivity(
      purpose: purpose,
      progress: const LibraryFileProgress(
        phase: LibraryFileTaskPhase.preparing,
      ),
    );
    return _running = _run(() {
      control.ensureCanStart();
      return start(control);
    });
  }

  Future<LibraryFileProgress?> _run(
    Future<LibraryFileTask> Function() start,
  ) async {
    final publication = LibraryFilePublication(() async {
      if (!_disposed) {
        await ref.read(libraryOrganizationPublicationProvider).refresh();
      }
    });
    Timer? preparationTimer;
    LibraryFileProgress? completed;
    var readingPreparation = false;
    preparationTimer = Timer.periodic(const Duration(milliseconds: 250), (
      _,
    ) async {
      if (readingPreparation || _selection == null || _task != null) return;
      readingPreparation = true;
      try {
        final progress = await _selection?.progress();
        if (preparationTimer?.isActive == true &&
            _task == null &&
            progress != null) {
          _accept(progress);
        }
      } on Object {
        // The preparation result owns the error and retires its unstarted records.
      } finally {
        readingPreparation = false;
      }
    });
    try {
      try {
        _task = await start();
        preparationTimer.cancel();
        if (_stopping) await _task!.cancel();
        while (true) {
          final progress = await _task!.progress();
          if (progress.isFinished) {
            completed = progress;
          } else {
            _accept(progress);
          }
          publication.observe(progress);
          if (progress.isFinished) break;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      } finally {
        preparationTimer.cancel();
        try {
          await _retireHandles();
        } finally {
          if (completed != null && completed.published > 0) {
            _accept(completed.withPhase(LibraryFileTaskPhase.refreshing));
          }
          if (!_disposed) await publication.finish();
        }
      }
      if (completed != null) _accept(completed);
    } on Object catch (error) {
      final previous = completed ?? (_disposed ? null : state.progress);
      final cancelledPreparation =
          _stopping &&
          error is LibraryFileFailure &&
          (error.code == "file_operation_selection_closed" ||
              error.code == "file_operation_start_cancelled");
      final failure = error is LibraryFileFailure
          ? error
          : LibraryFileFailure("file_operation_failed", error.toString());
      completed = LibraryFileProgress(
        phase: cancelledPreparation
            ? LibraryFileTaskPhase.cancelled
            : LibraryFileTaskPhase.needsAttention,
        total: previous?.total ?? 0,
        processed: previous?.processed ?? 0,
        published: previous?.published ?? 0,
        failed: previous?.failed ?? 0,
        cancelled: previous?.cancelled ?? 0,
        skipped: previous?.skipped ?? 0,
        export: previous?.export,
        failure: cancelledPreparation ? null : failure,
      );
      _accept(completed);
    } finally {
      await publication.close();
      _task = null;
      _selection = null;
      _startControl = null;
      _running = null;
    }
    return completed;
  }

  Future<void> _retireHandles() async {
    try {
      await _task?.close();
    } finally {
      _task = null;
      final selection = _selection;
      _selection = null;
      await selection?.close();
    }
  }

  void _accept(LibraryFileProgress progress) {
    if (_disposed) return;
    state = LibraryFileActivity(
      action: state.action,
      purpose: state.purpose,
      progress: progress,
      stopping: _stopping && !progress.isFinished,
    );
  }

  Future<void> cancel() async {
    if (_running == null) return;
    _stopping = true;
    _startControl?.cancel();
    if (!_disposed && state.progress != null) _accept(state.progress!);
    final selection = _selection;
    try {
      await _task?.cancel();
    } finally {
      await selection?.cancel();
    }
  }

  void dismiss() {
    if (_running == null && !_disposed) state = const LibraryFileActivity();
  }

  Future<void> close() async {
    _closing = true;
    final running = _running;
    try {
      await cancel();
    } finally {
      await running;
    }
  }
}
