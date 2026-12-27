import "dart:async";

import "library_foreground_reads.dart";
import "ports/library_photo_index_service.dart";

/// One pending start or progress read per kind. A progress read also signals
/// foreground demand to the native worker without cancelling its current run.
class LibraryPhotoIndexSchedule {
  LibraryPhotoIndexSchedule(
    this._foreground, {
    required this._start,
    required this._read,
  }) {
    _foreground.addListener(_demandChanged);
  }

  final LibraryForegroundReads _foreground;
  final Future<void> Function() _start;
  final void Function(LibraryIndexJob) _read;
  Timer? _timer;
  LibraryIndexJob? _polling;
  bool _catalogBusy = false;
  bool _waiting = false;
  bool _starting = false;
  bool _yielded = false;

  // A change just after a terminal read must be able to arm the next pass,
  // even if the future that admitted the old run has not returned yet.
  bool get hasPending => _waiting || _timer != null;
  bool get foregroundBusy => _catalogBusy || _foreground.isBusy;

  void setCatalogBusy(bool busy) {
    if (busy == _catalogBusy) return;
    _catalogBusy = busy;
    _demandChanged();
  }

  void startAfter(Duration delay) {
    cancel();
    _timer = Timer(delay, _dispatchStart);
  }

  Future<void> _dispatchStart() async {
    cancel();
    if (_starting) return;
    _starting = true;
    try {
      await _start();
    } finally {
      _starting = false;
    }
  }

  void waitForIdle() {
    cancel();
    _waiting = true;
    _demandChanged();
  }

  void poll(LibraryIndexJob job, {required bool yielded}) {
    cancel();
    _polling = job;
    _yielded = yielded;
    _timer = Timer(const Duration(milliseconds: 400), _dispatch);
    // A lease may have arrived while the previous bridge read was in flight.
    _demandChanged();
  }

  void _demandChanged() {
    if (_waiting) {
      if (foregroundBusy) {
        _timer?.cancel();
        _timer = null;
      } else {
        _timer ??= Timer(const Duration(milliseconds: 600), _dispatchStart);
      }
      return;
    }
    if (_polling != null && !_yielded && foregroundBusy) {
      // Rush only the transition to busy. Brief gaps between thumbnail reads
      // share the ordinary poll before work resumes.
      _dispatch();
    }
  }

  void _dispatch() {
    final job = _polling;
    cancel();
    if (job != null) _read(job);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _polling = null;
    _waiting = false;
  }

  void dispose() {
    cancel();
    _foreground.removeListener(_demandChanged);
  }
}
