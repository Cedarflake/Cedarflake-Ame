import "dart:async";

import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";

/// Each independent stream can replace one slow native read immediately.
/// Supersession revokes a result, but leaves its slot occupied until I/O ends.
class LibraryViewportReads {
  final queries = LibraryViewportReadQueue<LibraryQuerySnapshot>();
  final refreshes = LibraryViewportReadQueue<LibraryQuerySnapshot>();
  final pages = LibraryViewportReadQueue<LibrarySnapshot>();
  final timelines = LibraryViewportReadQueue<LibraryTimeline>();

  void retire() {
    queries.retire();
    refreshes.retire();
    pages.retire();
    timelines.retire();
  }
}

class LibraryViewportReadQueue<T extends Object> {
  static const _capacity = 2;
  int _generation = 0;
  int _running = 0;
  Completer<void>? _pending;

  Future<T?> run(Future<T?> Function() read) async {
    final generation = ++_generation;
    if (_running == _capacity) {
      _wakePending();
      final slot = Completer<void>();
      _pending = slot;
      await slot.future;
      if (generation != _generation) return null;
    }

    _running++;
    try {
      return await read();
    } finally {
      _running--;
      _wakePending();
    }
  }

  void retire() {
    _generation++;
    _wakePending();
  }

  void _wakePending() {
    _pending?.complete();
    _pending = null;
  }
}
