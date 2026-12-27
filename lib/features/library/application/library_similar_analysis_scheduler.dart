import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_models.dart";
import "../domain/library_similar_analysis.dart";
import "library_analysis_admission.dart";
import "library_analysis_control.dart";
import "library_foreground_reads.dart";
import "library_similar_analysis_controller.dart";

/// Similarity can suspend an open session for a read. Sleep or memory pressure
/// retires the session, and skipped sources retain their retry interval.
class LibrarySimilarAnalysisScheduler extends ChangeNotifier
    implements LibraryBackgroundAnalysis {
  LibrarySimilarAnalysisScheduler(
    this.analysis, {
    required LibraryForegroundReads foregroundReads,
  }) {
    _schedule = LibraryAnalysisAdmission(
      foreground: foregroundReads,
      automatic: true,
      suspended: true,
      isRunning: () => analysis.isRunning,
      eligible: (root) =>
          root == LibraryRootAvailability.available ||
          root == LibraryRootAvailability.unknown,
      start: _start,
      onDemand: _onDemand,
    );
    analysis.addListener(_analysisChanged);
  }

  final LibrarySimilarAnalysisController analysis;
  late final LibraryAnalysisAdmission _schedule;
  ({bool waiting, Object? error}) _reported = (waiting: false, error: null);
  Object? _environmentError;
  Future<void>? _closing;

  Object? get error => _environmentError ?? analysis.error;
  bool get isWaiting => _schedule.waiting;

  void _publish() {
    final status = (waiting: isWaiting, error: error);
    if (status == _reported) return;
    _reported = status;
    notifyListeners();
  }

  void setAutomatic(bool enabled) =>
      _schedule.setAutomatic(enabled, requestOnEnable: true);

  void updateCatalog({
    required BigInt revision,
    required Map<String, LibraryRootAvailability> roots,
    required bool isBusy,
  }) =>
      _schedule.updateCatalog(revision: revision, roots: roots, isBusy: isBusy);

  @override
  void setSuspended(bool value) =>
      _schedule.setSuspended(value || _environmentError != null);

  @override
  void memoryPressure() => _schedule.memoryPressure();

  void reportEnvironmentError(Object error, StackTrace stack) {
    if (_schedule.closed) return;
    _environmentError = error;
    setSuspended(true);
    _publish();
  }

  void browsingActivity() => _schedule.browsingActivity();

  void _start() {
    analysis.start();
    _publish();
  }

  void _onDemand(LibraryAnalysisDemand demand) {
    if (demand == LibraryAnalysisDemand.suspended && analysis.isRunning) {
      unawaited(analysis.stop());
    }
    analysis.setSuspended(demand != LibraryAnalysisDemand.available);
    _publish();
  }

  void _analysisChanged() {
    if (!_schedule.ownsRun || analysis.isRunning) return;
    final progress = analysis.progress;
    final retry = analysis.hasFailure || (progress?.skippedSources ?? 0) > 0;
    final disposition = switch (progress?.phase) {
      _ when retry => LibraryRunDisposition.retryLater,
      LibrarySimilarAnalysisPhase.cancelled =>
        LibraryRunDisposition.interrupted,
      _ => LibraryRunDisposition.settled,
    };
    _schedule.retire(disposition);
    _publish();
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _detach();
    await analysis.close();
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

final librarySimilarAnalysisSchedulerProvider =
    Provider<LibrarySimilarAnalysisScheduler?>((ref) {
      throw StateError(
        "Library similarity scheduling requires a lifecycle binding",
      );
    });
