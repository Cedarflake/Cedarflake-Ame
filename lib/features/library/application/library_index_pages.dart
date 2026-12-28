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
  _IndexRead? _pending;
  _IndexRead? _failed;
  int _inspected = 0;
  bool _disposed = false;

  bool _ready = false;
  int _cursor = 0;
  int _offset = 0;
  T? _page;
  bool get ready => _ready;
  // A new first page may be read behind the visible one. User navigation
  // still targets the displayed cursor and retires any such read.
  bool get reading => _pending != null && !_pending!.background;
  bool get failed => _failed != null;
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
      _pending = _failed = null;
      _erased = index.erased;
      _history.clear();
      _inspected = _cursor = _offset = 0;
      _page = null;
      onClear?.call();
      notifyListeners();
      return;
    }
    final progress = index.status;
    if (!failed &&
        _pending == null &&
        _offset == 0 &&
        _shouldRefresh(progress)) {
      unawaited(_read(progress.cursor, 0, background: _page != null));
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

  // An edit makes a snapshot taken before it obsolete, even at the same cursor.
  Future<void> reload() {
    final cutoff =
        _pending?.cursor ?? (_cursor == 0 ? index.status.cursor : _cursor);
    return _read(cutoff, _offset);
  }

  Future<void> retry() {
    final request = _failed;
    if (request == null) return Future.value();
    return _read(request.cursor, request.offset);
  }

  Future<void> next(int nextOffset) =>
      reading ? Future.value() : _read(_cursor, nextOffset);
  Future<void> previous() =>
      !reading && hasPrevious ? _read(_cursor, _history.last) : Future.value();

  Future<void> _read(
    int cutoff,
    int nextOffset, {
    bool background = false,
  }) async {
    if (_disposed) return;
    final request = _pending = _IndexRead(
      cutoff,
      nextOffset,
      background: background,
    );
    _inspected = index.status.completed;
    _failed = null;
    notifyListeners();
    final T result;
    try {
      result = await load(cursor: cutoff, offset: nextOffset);
    } on Object {
      if (request != _pending) return;
      _pending = null;
      _failed = request;
      notifyListeners();
      return;
    }
    if (request != _pending) return;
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
    _pending = null;
    onPage?.call(previous, result, moved);
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _pending = _failed = null;
    index.removeListener(_changed);
    super.dispose();
  }
}

class _IndexRead {
  _IndexRead(this.cursor, this.offset, {required this.background});

  final bool background;

  final int cursor;
  final int offset;
}
