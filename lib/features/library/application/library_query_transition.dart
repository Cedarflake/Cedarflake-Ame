import "../domain/library_state.dart";

/// Only query feedback is provisional. The retained window still receives
/// current scan status, task dismissals and preview updates during a read.
class LibraryQueryTransitionRead {
  LibraryQueryTransitionRead._(this.generation, LibraryState state)
    : activity = state.queryActivity,
      _pageError = state.pageErrorMessage,
      _previousPageError = state.previousPageErrorMessage,
      _timeError = state.timeNavigationErrorMessage;

  final int generation;
  final LibraryQueryActivity activity;
  final String? _pageError;
  final String? _previousPageError;
  final String? _timeError;

  LibraryState restore(
    LibraryState current, {
    LibraryQueryActivity? activity,
  }) => current.copyWith(
    queryActivity: activity ?? this.activity,
    isLoadingTimeline: false,
    pageErrorMessage: _pageError,
    previousPageErrorMessage: _previousPageError,
    timeNavigationErrorMessage: _timeError,
  );
}

/// Only the current request owns the provisional feedback.
class LibraryQueryTransition {
  LibraryQueryTransitionRead? _active;

  LibraryQueryTransitionRead? currentFor(int generation) {
    final active = _active;
    return active?.generation == generation ? active : null;
  }

  LibraryQueryTransitionRead begin({
    required int generation,
    required int previousGeneration,
    required LibraryState currentState,
  }) {
    final previous = currentFor(previousGeneration);
    final read = LibraryQueryTransitionRead._(
      generation,
      previous?.restore(currentState) ?? currentState,
    );
    retire();
    _active = read;
    return read;
  }

  bool finish(LibraryQueryTransitionRead read) {
    if (!identical(_active, read)) {
      return false;
    }
    return retire();
  }

  bool retire() {
    final hadActiveRead = _active != null;
    _active = null;
    return hadActiveRead;
  }
}
