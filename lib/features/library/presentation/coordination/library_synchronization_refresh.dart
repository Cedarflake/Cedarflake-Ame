import "../../application/library_browse_admission.dart";
import "../../application/library_query_update.dart";
import "../../application/library_result_refresh_queue.dart";
import "../../domain/library_state.dart";

/// A sync revision is satisfied only after a publication covers it.
class LibrarySynchronizationRefresh {
  LibrarySynchronizationRefresh({
    required this._readState,
    required this._refresh,
    required this._onFailureChanged,
  });

  final LibraryState Function() _readState;
  final Future<LibraryQueryUpdateOutcome> Function(BigInt revision) _refresh;
  final void Function(bool hasFailure) _onFailureChanged;
  late final _queue = LibraryResultRefreshQueue<BigInt>(_apply);
  bool _hasFailure = false;
  bool _disposed = false;

  BigInt get _published => _readState().catalogRevision ?? BigInt.zero;

  void queueRevision(BigInt revision) {
    if (_disposed ||
        revision <= (_queue.pending ?? BigInt.zero) ||
        revision <= _published) {
      return;
    }
    _queue.request(revision);
  }

  void publicationChanged() {
    final pending = _queue.pending;
    if (!_disposed && pending != null && _published >= pending) {
      _queue.retry();
    }
  }

  void retry() => _queue.retry();

  Future<LibraryQueryUpdateOutcome> _apply(BigInt target) async {
    if (_consume(target)) return LibraryQueryUpdateOutcome.applied;
    if (!LibraryBrowseAdmission(_readState()).canRefreshInBackground) {
      return LibraryQueryUpdateOutcome.busy;
    }
    final outcome = await _refresh(target);
    if (_disposed) return LibraryQueryUpdateOutcome.superseded;
    final covered = _consume(target);
    if (outcome == LibraryQueryUpdateOutcome.busy ||
        outcome == LibraryQueryUpdateOutcome.superseded) {
      return outcome;
    }
    if (covered) return LibraryQueryUpdateOutcome.applied;
    _setFailure(true);
    return LibraryQueryUpdateOutcome.failed;
  }

  bool _consume(BigInt target) {
    final published = _published;
    if (published < target) return false;
    final pending = _queue.pending;
    if (pending != null && pending <= published) _queue.clear();
    _setFailure(false);
    return true;
  }

  void _setFailure(bool failed) {
    if (_hasFailure == failed) return;
    _hasFailure = failed;
    _onFailureChanged(failed);
  }

  void dispose() {
    _disposed = true;
    _queue.dispose();
  }
}
