import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/library_photo_index.dart";
import "library_photo_index_controller.dart";

/// Holds one snapshot while paging. A clear or a new owner retires outstanding reads.
class LibraryIndexPages<T extends Object> extends ChangeNotifier {
  LibraryIndexPages({
    required this.index,
    required this.load,
    this.waitForCursor = true,
    this.isEmpty,
    this.onPage,
    this.onClear,
  }) : _erased = index.erased {
    index.addListener(_changed);
    unawaited(_inspect());
  }

  final LibraryPhotoIndexController index;
  final Future<T> Function({required int cursor, required int offset}) load;
  final bool waitForCursor;
  final bool Function(T)? isEmpty;
  final void Function(T? previous, T current, bool changedOffset)? onPage;
  final VoidCallback? onClear;
  final _history = <int>[];
  int _erased;
  int _request = 0;
  int _inspected = 0;
  bool _disposed = false;

  bool _ready = false;
  bool _reading = false;
  bool _failed = false;
  int _cursor = 0;
  int _offset = 0;
  T? _page;
  bool get ready => _ready;
  bool get reading => _reading;
  bool get failed => _failed;
  int get cursor => _cursor;
  int get offset => _offset;
  T? get page => _page;
  bool get hasPrevious => _history.isNotEmpty;

  Future<void> _inspect() async {
    await index.inspect();
    if (_disposed) return;
    _ready = true;
    _changed();
  }

  void _changed() {
    if (!_ready || _disposed) return;
    if (_erased != index.erased) {
      _request++;
      _erased = index.erased;
      _history.clear();
      _inspected = _cursor = _offset = 0;
      _reading = _failed = false;
      _page = null;
      onClear?.call();
      notifyListeners();
      return;
    }
    final progress = index.status;
    if (!_failed && !_reading && _offset == 0 && _shouldRefresh(progress)) {
      unawaited(_read(progress.cursor, 0));
    } else {
      notifyListeners();
    }
  }

  bool _shouldRefresh(LibraryIndexProgress progress) {
    if (waitForCursor && progress.cursor == 0) return false;
    if (_page == null) return true;
    if (progress.cursor == _cursor) return false;
    if (!progress.active || _cursor == 0) return true;
    // An empty people page may become usable before a long pass finishes.
    return isEmpty?.call(_page!) == true &&
        progress.completed - _inspected >= 24;
  }

  Future<void> reload() =>
      _read(_cursor == 0 ? index.status.cursor : _cursor, _offset);
  Future<void> next(int nextOffset) => _read(_cursor, nextOffset);
  Future<void> previous() =>
      hasPrevious ? _read(_cursor, _history.last) : Future.value();

  Future<void> _read(int cutoff, int nextOffset) async {
    if (_disposed || _reading) return;
    final request = ++_request;
    _inspected = index.status.completed;
    _reading = true;
    _failed = false;
    notifyListeners();
    final T result;
    try {
      result = await load(cursor: cutoff, offset: nextOffset);
    } on Object {
      if (request != _request) return;
      _reading = false;
      _failed = true;
      notifyListeners();
      return;
    }
    if (request != _request) return;
    final previous = _page;
    final moved = _offset != nextOffset;
    if (nextOffset == 0) {
      _history.clear();
    } else if (nextOffset > _offset) {
      _history.add(_offset);
    } else if (nextOffset < _offset) {
      _history.removeLast();
    }
    _cursor = cutoff;
    _offset = nextOffset;
    _page = result;
    _reading = false;
    onPage?.call(previous, result, moved);
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    index.removeListener(_changed);
    super.dispose();
  }
}
