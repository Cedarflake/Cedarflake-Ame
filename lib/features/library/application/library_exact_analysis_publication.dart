import "package:flutter/foundation.dart";

import "../domain/library_models.dart";
import "library_exact_analysis_controller.dart";
import "library_query_update.dart";
import "library_result_refresh_queue.dart";
import "ports/library_catalog.dart";

/// Reconciles gallery membership after native analysis has retired its stream.
class LibraryExactAnalysisPublication extends ChangeNotifier {
  LibraryExactAnalysisPublication(
    this._analysis, {
    required this._catalog,
    required this.readPublishedRevision,
    required this.refresh,
    required this.canRefresh,
  }) {
    _analysis.addListener(_onAnalysisChanged);
  }

  final LibraryExactAnalysisController _analysis;
  final LibraryCatalog _catalog;
  final BigInt? Function() readPublishedRevision;
  final Future<LibraryQueryUpdateOutcome> Function({
    required BigInt catalogRevision,
  })
  refresh;
  final bool Function() canRefresh;
  late final _queue = LibraryResultRefreshQueue<_AnalysisRetirement>(
    _publish,
    onSettled: notifyListeners,
  );
  String? _lastRunId;
  bool _isDisposed = false;

  bool get isPublishing {
    final progress = _analysis.progress;
    // Other listeners can observe retirement before this listener queues the refresh.
    final awaitingRetirement =
        !_analysis.isRunning &&
        progress != null &&
        progress.runId != _lastRunId;
    return _queue.active || awaitingRetirement;
  }

  bool get hasFailure => _queue.failed;

  void retry() {
    if (_isDisposed || !hasFailure) return;
    _queue.retry();
    notifyListeners();
  }

  void _onAnalysisChanged() {
    final progress = _analysis.progress;
    if (_isDisposed ||
        _analysis.isRunning ||
        progress == null ||
        progress.runId == _lastRunId) {
      return;
    }
    _lastRunId = progress.runId;
    _queue.request(_AnalysisRetirement(), delay: null);
    notifyListeners();
  }

  Future<LibraryQueryUpdateOutcome> _publish(_AnalysisRetirement event) async {
    if (!canRefresh()) return LibraryQueryUpdateOutcome.busy;
    try {
      // A zero-read run can make evidence retained across a restart visible.
      final required = event.revision ??= (await _catalog.load(
        maxItems: 1,
        query: const LibraryGalleryQuery(),
      )).revision;
      if (_isDisposed) return LibraryQueryUpdateOutcome.superseded;
      final published = readPublishedRevision();
      if (published != null && published >= required) {
        return LibraryQueryUpdateOutcome.applied;
      }
      if (!canRefresh()) return LibraryQueryUpdateOutcome.busy;
      return await refresh(catalogRevision: required);
    } on Object {
      return LibraryQueryUpdateOutcome.failed;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _queue.dispose();
    _analysis.removeListener(_onAnalysisChanged);
    super.dispose();
  }
}

class _AnalysisRetirement {
  BigInt? revision;
}
