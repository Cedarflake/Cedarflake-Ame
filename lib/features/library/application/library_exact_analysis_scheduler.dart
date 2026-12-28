import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_exact_duplicates.dart";
import "../domain/library_models.dart";
import "library_analysis_admission.dart";
import "library_analysis_control.dart";
import "library_exact_analysis_controller.dart";
import "library_foreground_reads.dart";

typedef _ExactStatus = ({bool paused, bool pending, bool waiting});

/// Exact reads retire the native stream on foreground demand. A failure waits
/// for an explicit retry or a new generation instead of an idle retry loop.
class LibraryExactAnalysisScheduler extends ChangeNotifier
    implements LibraryBackgroundAnalysis {
  LibraryExactAnalysisScheduler(
    this.analysis, {
    Duration idleDelay = const Duration(seconds: 3),
    bool paused = false,
    LibraryForegroundReads? foregroundReads,
  }) {
    _schedule = LibraryAnalysisAdmission(
      foreground: foregroundReads,
      automatic: !paused,
      suspended: false,
      idleDelay: idleDelay,
      isRunning: () => analysis.isRunning,
      eligible: (_) => true,
      start: _start,
      onDemand: _onDemand,
    );
    _reported = _status;
    analysis.addListener(_analysisChanged);
  }

  final LibraryExactAnalysisController analysis;
  late final LibraryAnalysisAdmission _schedule;
  late _ExactStatus _reported;
  Future<void>? _closing;

  bool get isPaused => !_schedule.automatic;
  bool get hasPendingChanges => _schedule.pending;
  bool get isWaiting => _schedule.waiting;

  _ExactStatus get _status =>
      (paused: isPaused, pending: hasPendingChanges, waiting: isWaiting);

  void _publish() {
    final status = _status;
    if (status == _reported) return;
    _reported = status;
    notifyListeners();
  }

  void updateCatalog({
    required BigInt? revision,
    required Map<String, LibraryRootAvailability> roots,
    required bool isBusy,
  }) =>
      _schedule.updateCatalog(revision: revision, roots: roots, isBusy: isBusy);

  void setPaused(bool paused) => _schedule.setAutomatic(!paused);
  void requestNow() => _schedule.requestNow();
  void browsingActivity() => _schedule.browsingActivity();

  @override
  void setSuspended(bool value) => _schedule.setSuspended(value);

  @override
  void memoryPressure() => _schedule.memoryPressure();

  void _onDemand(LibraryAnalysisDemand demand) {
    if (demand != LibraryAnalysisDemand.available &&
        _schedule.ownsRun &&
        analysis.isRunning) {
      unawaited(analysis.stop());
    }
    _publish();
  }

  void _start() {
    analysis.start();
    _publish();
  }

  void _analysisChanged() {
    if (!_schedule.ownsRun || analysis.isRunning) return;
    final complete =
        analysis.hasFailure ||
        analysis.progress?.phase == LibraryExactAnalysisPhase.completed;
    _schedule.retire(
      complete
          ? LibraryRunDisposition.settled
          : LibraryRunDisposition.interrupted,
    );
    _publish();
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _detach();
    await Future.wait<void>([
      analysis.stop(),
      analysis.whenStopped,
    ]).timeout(const Duration(seconds: 10));
  }

  void _detach() {
    if (_schedule.closed) return;
    _schedule.dispose();
    analysis.removeListener(_analysisChanged);
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }
}

// The desktop composition root supplies its native lifecycle-owned instance.
final libraryExactAnalysisSchedulerProvider =
    Provider<LibraryExactAnalysisScheduler?>((ref) {
      throw StateError(
        "LibraryExactAnalysisScheduler must be bound during application startup",
      );
    });
