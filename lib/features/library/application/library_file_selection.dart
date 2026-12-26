import "../domain/library_file_operations.dart";
import "ports/library_file_operations.dart";

class LibraryFileSelectionSession {
  LibraryFileSelectionSession(this.service, this.selection);
  final LibraryFileOperations service;
  final LibraryFileSelection selection;
  LibraryFileSelectionDraft? _draft;
  Future<LibraryFileSelectionSummary>? _preparing;
  Future<void>? _closing;
  Future<void>? _cancellation;
  bool _cancelled = false;

  void _check() {
    if (_cancelled) {
      throw const LibraryFileFailure(
        "file_operation_selection_closed",
        "Selection was retired",
      );
    }
  }

  Future<LibraryFileSelectionSummary> prepare() => _preparing ??= _prepare();

  Future<LibraryFileSelectionSummary> _prepare() async {
    _check();
    final draft = await service.open(selection);
    _draft = draft;
    _check();
    switch (selection) {
      case LibraryDuplicateCleanup(:final groups):
        for (var start = 0; start < groups.length; start += 256) {
          _check();
          await draft.appendGroups(
            groups.sublist(start, (start + 256).clamp(0, groups.length)),
          );
        }
      case LibraryFilesInGallery(:final selection) ||
          LibraryCleanupInGallery(:final selection) ||
          LibraryFileGroupsInGallery(:final selection):
        for (var start = 0; start < selection.assetIds.length; start += 256) {
          _check();
          await draft.appendIds(
            selection.assetIds.sublist(
              start,
              (start + 256).clamp(0, selection.assetIds.length),
            ),
          );
        }
      case LibraryFilesAtLocations(:final locations):
        for (var start = 0; start < locations.length; start += 256) {
          _check();
          await draft.appendLocations(
            locations.sublist(start, (start + 256).clamp(0, locations.length)),
          );
        }
    }
    _check();
    final summary = await draft.prepare();
    _check();
    return summary;
  }

  Future<List<LibraryFileNamingExample>> namingExamples(
    String template, {
    required bool rename,
    int after = 0,
    int limit = 1,
  }) async {
    await prepare();
    _check();
    final samples = await _draft!.namingExamples(
      template,
      rename: rename,
      after: after,
      limit: limit,
    );
    _check();
    return samples;
  }

  Future<LibraryFileTask> execute(
    String batchId,
    LibraryFileCommand command,
  ) async {
    await prepare();
    _check();
    return _draft!.execute(batchId, command);
  }

  Future<LibraryFileProgress?> progress() async => _draft?.progress();

  Future<void> cancel() => _cancellation ??= _cancel();

  Future<void> _cancel() async {
    _cancelled = true;
    await _draft?.cancel();
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      await cancel();
    } finally {
      try {
        await _preparing;
      } on Object {
        // The caller of prepare receives the original failure.
      }
      final draft = _draft;
      _draft = null;
      await draft?.close();
    }
  }
}
