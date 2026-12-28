import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/library_models.dart";
import "library_foreground_reads.dart";

enum LibraryAnalysisDemand { available, foreground, suspended }

enum LibraryRunDisposition { settled, interrupted, retryLater }

enum _StartTrigger { work, beginIdle, expedite }

/// Admits the latest pending catalog generation after an idle interval.
/// Input delays new work. Only resource demand can interrupt an admitted job.
class LibraryAnalysisAdmission {
  LibraryAnalysisAdmission({
    required this._foreground,
    required this._automatic,
    required this._suspended,
    required this._isRunning,
    required this._eligible,
    required this._start,
    required this._onDemand,
    this.idleDelay = const Duration(seconds: 3),
  }) {
    _foreground?.addListener(_foregroundChanged);
  }

  final LibraryForegroundReads? _foreground;
  final bool Function() _isRunning;
  final bool Function(LibraryRootAvailability) _eligible;
  final void Function() _start;
  final void Function(LibraryAnalysisDemand) _onDemand;
  final Duration idleDelay;

  BigInt? _revision;
  Map<String, LibraryRootAvailability> _roots = const {};
  int _generation = 0;
  int? _active;
  bool _pending = false;
  bool _catalogBusy = true;
  bool _automatic;
  bool _suspended;
  bool _closed = false;
  Timer? _idle;
  Timer? _retry;
  Timer? _pressure;

  bool get closed => _closed;
  bool get ownsRun => _active != null;
  bool get automatic => _automatic;
  bool get pending => _pending;
  bool get waiting => _automatic && _pending && !_isRunning();
  bool get _foregroundBusy => _catalogBusy || (_foreground?.isBusy ?? false);
  bool get _coolingDown => _retry != null || _pressure != null;

  LibraryAnalysisDemand get _demand {
    if (!_automatic || _suspended || _pressure != null) {
      return LibraryAnalysisDemand.suspended;
    }
    if (_foregroundBusy) {
      return LibraryAnalysisDemand.foreground;
    }
    return LibraryAnalysisDemand.available;
  }

  void updateCatalog({
    required BigInt? revision,
    required Map<String, LibraryRootAvailability> roots,
    required bool isBusy,
  }) {
    if (_closed) return;
    final changed = revision != _revision || !mapEquals(roots, _roots);
    final busyChanged = _catalogBusy != isBusy;
    if (!changed && !busyChanged) return;
    final beginIdle = busyChanged || !_pending;
    _catalogBusy = isBusy;
    if (changed) {
      _revision = revision;
      _roots = Map.unmodifiable(roots);
      _request();
    }
    _reconcile(beginIdle ? _StartTrigger.beginIdle : _StartTrigger.work);
  }

  void setAutomatic(bool enabled, {bool requestOnEnable = false}) {
    if (_closed || enabled == _automatic) return;
    _automatic = enabled;
    _retry?.cancel();
    _retry = null;
    if (enabled && requestOnEnable) _request();
    _reconcile();
  }

  void setSuspended(bool suspended) {
    if (_closed || _suspended == suspended) return;
    _suspended = suspended;
    _reconcile();
  }

  void memoryPressure() {
    if (_closed) return;
    _pressure?.cancel();
    _pressure = Timer(const Duration(minutes: 1), () {
      _pressure = null;
      _reconcile(_StartTrigger.expedite);
    });
    _reconcile();
  }

  void browsingActivity() {
    if (_closed || _isRunning()) return;
    _cancelIdle();
    _schedule(_StartTrigger.beginIdle);
  }

  void _request() {
    _generation++;
    _pending = true;
  }

  void requestNow() {
    if (_closed || !_automatic) return;
    _request();
    _cancelIdle();
    _reconcile(_StartTrigger.expedite);
  }

  void _foregroundChanged() => _reconcile(_StartTrigger.beginIdle);

  void _reconcile([_StartTrigger trigger = _StartTrigger.work]) {
    if (_closed) return;
    if (!_automatic || _suspended || _foregroundBusy) _cancelIdle();
    _onDemand(_demand);
    _schedule(trigger);
  }

  bool get _canWaitForIdle =>
      !_closed &&
      _automatic &&
      !_suspended &&
      !_foregroundBusy &&
      _pending &&
      _active == null &&
      _revision != null &&
      _roots.values.any(_eligible) &&
      !_isRunning();

  void _schedule([_StartTrigger trigger = _StartTrigger.work]) {
    if (_idle != null || !_canWaitForIdle) return;
    // The last input's quiet interval can overlap a cooldown. Neither a
    // passive revision nor the release of a cooldown moves that deadline.
    if (_coolingDown && trigger != _StartTrigger.beginIdle) return;
    final delay = trigger == _StartTrigger.expedite ? Duration.zero : idleDelay;
    _idle = Timer(delay, () {
      _idle = null;
      if (_coolingDown || !_canWaitForIdle) return;
      _active = _generation;
      _start();
    });
  }

  /// A retiring run never consumes a change that came in after admission.
  void retire(LibraryRunDisposition disposition) {
    final active = _active;
    if (_closed || active == null || _isRunning()) return;
    _active = null;
    if (active == _generation) {
      _pending = disposition != LibraryRunDisposition.settled;
      if (disposition == LibraryRunDisposition.retryLater && _automatic) {
        _retry = Timer(const Duration(minutes: 1), () {
          _retry = null;
          _schedule(_StartTrigger.expedite);
        });
      }
    }
    _schedule();
  }

  void _cancelIdle() {
    _idle?.cancel();
    _idle = null;
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _cancelIdle();
    _retry?.cancel();
    _pressure?.cancel();
    _foreground?.removeListener(_foregroundChanged);
  }
}
