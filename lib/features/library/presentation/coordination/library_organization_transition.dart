import "dart:async";

import "../../domain/library_models.dart";

sealed class LibraryOrganizationCommand {}

enum LibraryOrganizationAction implements LibraryOrganizationCommand {
  exclusive,
  exit,
}

/// Settings may retire a transient filter while navigation is waiting for
/// this read. Revise the same destination without losing the chosen queue.
final class LibraryReviewQuery implements LibraryOrganizationCommand {
  LibraryReviewQuery(this.query);
  LibraryGalleryQuery query;
}

/// Gives workspace navigation exclusive ownership after the current mode change.
class LibraryOrganizationTransition {
  ({LibraryOrganizationCommand command, Completer<void> completion})?
  _operation;
  bool _navigating = false;
  int _generation = 0;

  bool get isRunning => _operation != null;
  bool get isNavigating => _navigating;
  bool get busy => isRunning || isNavigating;
  int get generation => _generation;
  bool owns(int generation) => generation == _generation;

  bool adjustQuery(LibraryGalleryQuery Function(LibraryGalleryQuery) update) {
    final command = _operation?.command;
    if (command is! LibraryReviewQuery) return false;
    command.query = update(command.query);
    return true;
  }

  Future<void> run(
    Future<void> Function() action, {
    required LibraryOrganizationCommand command,
  }) async {
    if (_navigating) return;
    final previous = _operation;
    if (previous != null && command != LibraryOrganizationAction.exit) {
      // Clearing a search may immediately submit its replacement, before the
      // cancelled query's finally runs. Save and resume stay exclusive.
      if (command is! LibraryReviewQuery ||
          previous.command is! LibraryReviewQuery) {
        return;
      }
    }
    _generation++;
    final completion = Completer<void>();
    _operation = (command: command, completion: completion);
    try {
      await action();
    } finally {
      if (identical(_operation?.completion, completion)) _operation = null;
      completion.complete();
    }
  }

  Future<void> navigate(Future<void> Function() action) async {
    assert(!_navigating);
    _navigating = true;
    try {
      final pending = _operation;
      if (pending != null) await pending.completion.future;
      _generation++;
      await action();
    } finally {
      _navigating = false;
    }
  }
}
