import "dart:async";

import "library_analysis_catalog.dart";
import "library_classification_lifecycle.dart";
import "library_exact_analysis_scheduler.dart";
import "library_similar_analysis_scheduler.dart";

/// Dispatch only the inputs used by each worker. Native sessions, cancellation
/// and the generation of an admitted run stay with their respective owners.
class LibraryAnalysisWorkers {
  LibraryAnalysisWorkers({
    required this._exact,
    required this._similar,
    required this._classification,
  });

  final LibraryExactAnalysisScheduler? _exact;
  final LibrarySimilarAnalysisScheduler? _similar;
  final LibraryClassificationLifecycle? _classification;
  Timer? _inputWindow;
  bool _moreInput = false;
  bool _disposed = false;

  bool get isActive =>
      _exact != null || _similar != null || _classification != null;

  void accept(LibraryAnalysisInputs? previous, LibraryAnalysisInputs next) {
    if (_disposed) return;
    final changed = previous?.work != next.work;
    if (changed || previous?.roots != next.roots) {
      _similar?.updateCatalog(
        revision: next.work.revision,
        roots: next.roots,
        isBusy: next.work.isBusy,
      );
      _exact?.updateCatalog(
        revision: next.work.revision,
        roots: next.roots,
        isBusy: next.work.isBusy,
      );
    }
    if (changed ||
        previous?.availableGenerations != next.availableGenerations) {
      _classification?.updateCatalog(
        revision: next.work.revision,
        availableRoots: next.availableGenerations,
        isBusy: next.work.isBusy,
      );
    }
  }

  // The first event defers idle admission immediately. During a drag only the
  // latest event matters; real foreground read leases are never throttled.
  void browsingActivity() {
    if (_disposed || !isActive) return;
    if (_inputWindow != null) {
      _moreInput = true;
      return;
    }
    _exact?.browsingActivity();
    _similar?.browsingActivity();
    _classification?.browsingActivity();
    _inputWindow = Timer(const Duration(milliseconds: 100), () {
      _inputWindow = null;
      if (_moreInput) {
        _moreInput = false;
        browsingActivity();
      }
    });
  }

  void dispose() {
    _disposed = true;
    _inputWindow?.cancel();
  }
}
