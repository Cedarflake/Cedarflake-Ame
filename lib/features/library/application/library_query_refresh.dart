import "dart:async";
import "dart:collection";

import "library_catalog_publication.dart";
import "library_query_projection.dart";
import "library_query_update.dart";

export "library_query_update.dart";

class LibraryQueryIntent {
  LibraryQueryIntent._();

  bool _current = true;
  bool get isCurrent => _current;
}

class _ActiveQueryAttempt {
  _ActiveQueryAttempt(this.generation);

  final int generation;
  final Completer<LibraryQueryUpdateOutcome> completion = Completer();
}

class _Refresh {
  _Refresh(this.attempt, this.intent);

  final LibraryQueryAttempt attempt;
  final LibraryQueryIntent? intent;
  final completion = Completer<bool>();
}

/// User queries may replace a projection; committed refresh obligations survive
/// that replacement and resume against the user's latest published query.
class LibraryQueryRefreshCoordinator {
  LibraryQueryRefreshCoordinator(
    this._publications, [
    LibraryQueryProjections? projections,
  ]) : _projections = projections ?? LibraryQueryProjections();

  final LibraryCatalogPublicationCoordinator _publications;
  final LibraryQueryProjections _projections;
  _ActiveQueryAttempt? _active;
  final _waiting = Queue<_Refresh>();
  bool _draining = false;
  int _generation = 0;
  LibraryQueryIntent _selection = LibraryQueryIntent._();
  LibraryQueryIntent _scope = LibraryQueryIntent._();
  bool _isDisposed = false;

  bool get defersPrefetch => _draining;

  LibraryQueryIntent captureUserIntent() => _selection;
  LibraryQueryIntent captureScope() => _scope;

  // Choosing the displayed scope again supersedes a folder picker, but
  // leaves reads and cursor repairs for that scope in charge.
  void retireDeferredSelection() {
    _selection._current = false;
    if (!_isDisposed) _selection = LibraryQueryIntent._();
  }

  Future<LibraryQueryUpdateOutcome> runUser(LibraryQueryAttempt attempt) {
    _advanceIntent();
    return _start(attempt).completion.future;
  }

  Future<LibraryQueryUpdateOutcome> runForIntent(
    LibraryQueryIntent intent,
    LibraryQueryAttempt attempt,
  ) {
    if (!identical(intent, _selection) || !intent.isCurrent) {
      return Future.value(LibraryQueryUpdateOutcome.superseded);
    }
    return runUser(attempt);
  }

  Future<LibraryQueryUpdateOutcome> runPassive(LibraryQueryAttempt attempt) {
    if (_isDisposed) {
      return Future.value(LibraryQueryUpdateOutcome.superseded);
    }
    if (_active != null || _draining || _publications.isReserved) {
      return Future.value(LibraryQueryUpdateOutcome.busy);
    }
    return _start(attempt).completion.future;
  }

  Future<bool> refreshCommitted(LibraryQueryAttempt attempt) =>
      _enqueue(attempt);

  Future<bool> recoverCurrent(LibraryQueryAttempt attempt) =>
      _enqueue(attempt, intent: captureScope());

  Future<bool> _enqueue(
    LibraryQueryAttempt attempt, {
    LibraryQueryIntent? intent,
  }) {
    if (_isDisposed) return Future.value(false);
    final request = _Refresh(attempt, intent);
    _waiting.add(request);
    if (!_draining) unawaited(_drain());
    return request.completion.future;
  }

  // A stale page can be waiting behind a committed change when the user
  // selects a date. Release that page immediately; the seek needs its cursor.
  // Committed changes keep their place and follow the user's next result.
  void _advanceIntent() {
    retireDeferredSelection();
    _scope._current = false;
    if (!_isDisposed) _scope = LibraryQueryIntent._();
    _waiting.removeWhere((request) {
      if (!_isDisposed && request.intent == null) return false;
      request.completion.complete(false);
      return true;
    });
  }

  Future<void> _drain() async {
    _draining = true;
    try {
      while (_waiting.isNotEmpty) {
        final request = _waiting.removeFirst();
        try {
          final result = await _refresh(request);
          request.completion.complete(result);
        } on Object catch (error, stack) {
          request.completion.completeError(error, stack);
        }
      }
    } finally {
      _draining = false;
    }
  }

  Future<bool> _refresh(_Refresh refresh) async {
    bool isCurrent() => !_isDisposed && (refresh.intent?.isCurrent ?? true);
    while (isCurrent()) {
      final active = _active;
      if (active != null) {
        await active.completion.future;
        continue;
      }
      if (!await _publications.waitUntilAvailable() || !isCurrent()) {
        return false;
      }
      if (_active != null || _publications.isReserved) {
        continue;
      }
      final publicationGeneration = _publications.generation;
      final positionGeneration = _projections.generation;
      final request = _start(refresh.attempt);
      final outcome = await request.completion.future;
      if (outcome == LibraryQueryUpdateOutcome.applied) {
        return true;
      }
      final wasReplaced =
          request.generation != _generation ||
          publicationGeneration != _publications.generation ||
          positionGeneration != _projections.generation;
      if (wasReplaced &&
          (outcome == LibraryQueryUpdateOutcome.superseded ||
              outcome == LibraryQueryUpdateOutcome.busy)) {
        continue;
      }
      return false;
    }
    return false;
  }

  void invalidate() {
    _generation += 1;
    _advanceIntent();
    _retireActive();
  }

  void dispose() {
    _isDisposed = true;
    invalidate();
  }

  _ActiveQueryAttempt _start(LibraryQueryAttempt attempt) {
    final request = _ActiveQueryAttempt(++_generation);
    if (_isDisposed) {
      request.completion.complete(LibraryQueryUpdateOutcome.superseded);
      return request;
    }
    _retireActive();
    _active = request;
    unawaited(_execute(request, attempt));
    return request;
  }

  void _retireActive() {
    final active = _active;
    _active = null;
    // The underlying read stays owned by _execute until it settles.
    if (active != null && !active.completion.isCompleted) {
      active.completion.complete(LibraryQueryUpdateOutcome.superseded);
    }
  }

  Future<void> _execute(
    _ActiveQueryAttempt request,
    LibraryQueryAttempt attempt,
  ) async {
    try {
      final outcome = await attempt();
      if (!request.completion.isCompleted) {
        request.completion.complete(outcome);
      }
    } on Object catch (error, stackTrace) {
      if (!request.completion.isCompleted) {
        request.completion.completeError(error, stackTrace);
      }
    } finally {
      if (identical(_active, request)) {
        _active = null;
      }
    }
  }
}
