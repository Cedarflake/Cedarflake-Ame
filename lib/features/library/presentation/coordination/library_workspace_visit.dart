import "dart:async";

import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_query_activity.dart";
import "library_browse_session.dart";
import "library_organization_mode.dart";

/// A new click retires the old visit even when it returns to the same workspace.
/// The viewport remains responsible for cancelling and fencing its physical read.
class LibraryWorkspaceVisit {
  LibraryWorkspaceVisit(this.destination, this.session);

  final LibraryWorkspace destination;
  final LibraryBrowseSession? session;
  final _cancelled = Completer<void>();
  LibraryQueryLoading? _read;

  bool get retired => _cancelled.isCompleted;

  Future<BigInt?> admissionBoundary(Future<BigInt> Function() read) {
    if (retired) return Future.value();
    return Future.any([read(), _cancelled.future.then<BigInt?>((_) => null)]);
  }

  Future<void> prepare(
    LibraryReviewSurface surface,
    Future<void> Function(LibraryWorkspace) prepareNavigation,
  ) {
    if (retired) return Future.value();
    return Future.any([
      _trackRead(surface, () => prepareNavigation(destination)),
      _cancelled.future,
    ]);
  }

  Future<bool> restore(
    LibraryReviewSurface surface,
    LibraryReviewBrowseState browse,
  ) {
    if (retired) return Future.value(false);
    return _trackRead(
      surface,
      () => surface.showReviewQuery(browse.query, position: browse.position),
      expected: browse.query,
    );
  }

  Future<T> _trackRead<T>(
    LibraryReviewSurface surface,
    Future<T> Function() start, {
    LibraryGalleryQuery? expected,
  }) async {
    final before = surface.library.queryActivity;
    final result = start();
    final activity = surface.library.queryActivity;
    if (activity is LibraryQueryLoading &&
        !identical(before, activity) &&
        (expected == null || activity.requestedQuery == expected)) {
      _read = activity;
    }
    try {
      return await result;
    } finally {
      _read = null;
    }
  }

  void retire(
    LibraryReviewSurface surface,
    void Function()? cancelPendingRead,
  ) {
    if (retired) return;
    _cancelled.complete();
    // A later user command can own a different read for the very same query.
    if (cancelPendingRead != null &&
        _read != null &&
        identical(surface.library.queryActivity, _read)) {
      cancelPendingRead();
    }
  }
}
