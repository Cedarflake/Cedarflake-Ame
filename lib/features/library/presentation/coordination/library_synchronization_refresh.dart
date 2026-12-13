import "dart:async";

import "../../application/library_browse_admission.dart";
import "../../application/library_query_update.dart";
import "../../domain/library_state.dart";

/// Coalesces synchronization revisions without taking catalog publication authority.
class LibrarySynchronizationRefresh {
  LibrarySynchronizationRefresh({
    required this._readState,
    required this._refresh,
    required this._onFailureChanged,
  });

  final LibraryState Function() _readState;
  final Future<LibraryQueryUpdateOutcome> Function(BigInt revision) _refresh;
  final void Function(bool hasFailure) _onFailureChanged;
  BigInt? _pendingRevision;
  Timer? _retryTimer;
  bool _isApplying = false;
  bool _hasFailure = false;
  bool _isDisposed = false;

  void queueRevision(BigInt revision) {
    final pending = _pendingRevision;
    if (_isDisposed ||
        (pending != null && revision <= pending) ||
        revision <= (_readState().catalogRevision ?? BigInt.zero)) {
      return;
    }
    _pendingRevision = revision;
    _schedule();
  }

  void publicationChanged() {
    final pending = _pendingRevision;
    if (!_isDisposed &&
        pending != null &&
        (_readState().catalogRevision ?? BigInt.zero) >= pending) {
      _schedule();
    }
  }

  void retry() {
    if (_pendingRevision != null) {
      _schedule();
    }
  }

  void dispose() {
    _isDisposed = true;
    _retryTimer?.cancel();
  }

  void _schedule() {
    if (_isApplying || _isDisposed) {
      return;
    }
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration.zero, () => unawaited(_drain()));
  }

  bool _consumePublishedRevision(BigInt target) {
    final published = _readState().catalogRevision ?? BigInt.zero;
    if (published < target) return false;
    final pending = _pendingRevision;
    if (pending != null && pending <= published) {
      _pendingRevision = null;
    }
    _setFailure(false);
    return true;
  }

  Future<void> _drain() async {
    if (_isApplying || _isDisposed) {
      return;
    }
    final target = _pendingRevision;
    if (target == null || _consumePublishedRevision(target)) {
      return;
    }
    if (!LibraryBrowseAdmission(_readState()).canReadPage) {
      _retryTimer = Timer(const Duration(milliseconds: 250), _schedule);
      return;
    }
    // Status changes can repeat the same revision while its read is in flight.
    // Keep that target pending until publication, including across explicit retry.
    _isApplying = true;
    late final LibraryQueryUpdateOutcome outcome;
    try {
      outcome = await _refresh(target);
    } finally {
      _isApplying = false;
    }
    if (_isDisposed) {
      return;
    }
    final targetPublished = _consumePublishedRevision(target);
    final pending = _pendingRevision;
    if (pending == null) return;
    switch (outcome) {
      case LibraryQueryUpdateOutcome.busy:
      case LibraryQueryUpdateOutcome.superseded:
        _retryTimer = Timer(const Duration(milliseconds: 250), _schedule);
        return;
      case LibraryQueryUpdateOutcome.applied:
      case LibraryQueryUpdateOutcome.failed:
        // An applied read still has to expose the requested catalog revision.
        if (!targetPublished) _setFailure(true);
        if (pending > target) _schedule();
    }
  }

  void _setFailure(bool hasFailure) {
    if (_hasFailure == hasFailure) {
      return;
    }
    _hasFailure = hasFailure;
    _onFailureChanged(hasFailure);
  }
}
