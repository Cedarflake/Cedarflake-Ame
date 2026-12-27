import "dart:async";

import "library_query_update.dart";

/// One in-flight read and the latest demand per result stream. A newer frame
/// may expedite a delayed batch without postponing an earlier deadline.
class LibraryResultRefreshQueue<T extends Object> {
  LibraryResultRefreshQueue(this._apply, {this.onSettled});

  final Future<LibraryQueryUpdateOutcome> Function(T) _apply;
  final void Function()? onSettled;
  _RefreshDemand<T>? _pending;
  Timer? _timer;
  bool _running = false;
  bool _failed = false;
  bool _disposed = false;

  T? get pending => _pending?.target;
  bool get failed => _failed;
  bool get active => _pending != null && !_failed;

  /// A null delay starts a terminal check in the caller's turn. Zero batches
  /// synchronous notifications into the next turn.
  void request(T target, {Duration? delay = Duration.zero}) {
    if (_disposed) return;
    final previous = _pending;
    if (previous?.target != target) {
      _pending = _RefreshDemand(target, delay);
      _failed = false;
    } else if (_failed || delay == previous?.delay) {
      return;
    } else {
      previous!.delay = delay;
    }
    if (_running) return;
    if (_timer != null && delay != null && delay > Duration.zero) return;
    _schedule(delay);
  }

  void retry() {
    if (_disposed || _running || _pending == null) return;
    _failed = false;
    _schedule(_pending!.delay);
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _failed = false;
  }

  void _schedule(Duration? delay) {
    _timer?.cancel();
    if (delay == null) {
      unawaited(_drain());
    } else {
      _timer = Timer(delay, _drain);
    }
  }

  Future<void> _drain() async {
    _timer = null;
    final demand = _pending;
    if (_disposed || demand == null || _running) return;
    _running = true;
    final LibraryQueryUpdateOutcome outcome;
    try {
      outcome = await _apply(demand.target);
    } finally {
      _running = false;
    }
    if (_disposed) return;
    final next = _pending;
    if (next != null) {
      switch (outcome) {
        case LibraryQueryUpdateOutcome.busy:
        case LibraryQueryUpdateOutcome.superseded:
          _schedule(const Duration(milliseconds: 250));
        case LibraryQueryUpdateOutcome.applied:
        case LibraryQueryUpdateOutcome.failed:
          if (!identical(demand, next)) {
            _schedule(next.delay);
          } else if (outcome == LibraryQueryUpdateOutcome.applied) {
            _pending = null;
          } else {
            _failed = true;
          }
      }
    }
    onSettled?.call();
  }

  void dispose() {
    _disposed = true;
    clear();
  }
}

class _RefreshDemand<T> {
  _RefreshDemand(this.target, this.delay);
  final T target;
  Duration? delay;
}
