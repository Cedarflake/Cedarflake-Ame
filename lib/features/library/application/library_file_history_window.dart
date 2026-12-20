import "dart:async";

import "package:flutter/foundation.dart";

/// Keeps cursors for visited ranges and only the nearby rows in memory.
class LibraryFileHistoryWindow<T> extends ChangeNotifier {
  LibraryFileHistoryWindow(this._read, this._id);

  static const _batchSize = 40;
  static const _maxBatches = 6;
  static const _lookAhead = 5;

  final Future<List<T>> Function({required BigInt? before, required int limit})
  _read;
  final BigInt Function(T) _id;
  final _cursors = <BigInt?>[null];
  final _rows = <int, List<T>>{};
  final _stale = <int>{};
  int _count = 0;
  BigInt? _newestId;
  int? _requested;
  Object? _pending;
  bool _started = false;
  bool _failed = false;

  int get count => _count;
  BigInt? get newestId => _newestId;
  bool get started => _started;
  bool get failed => _failed;
  bool get loading => _pending != null;

  void open() {
    if (!_started) unawaited(_load(null));
  }

  void retry() {
    if (_failed) unawaited(_load(_requested));
  }

  void refresh() {
    if (_started) unawaited(_load(null));
  }

  // Recovery and report generation update existing rows without reordering them.
  void revalidate() {
    if (_count == 0 || (_requested == null && loading)) {
      refresh();
      return;
    }
    _pending = null;
    _failed = false;
    _stale.addAll(_rows.keys);
    notifyListeners();
  }

  T? itemAt(int index) => _rows[index ~/ _batchSize]?[index % _batchSize];

  void ensureItem(int index) {
    if (loading || _failed || index >= _count) return;
    final batch = index ~/ _batchSize;
    if (!_rows.containsKey(batch) || _stale.contains(batch)) {
      unawaited(_load(batch));
      return;
    }
    final offset = index % _batchSize;
    if (offset >= _batchSize - _lookAhead &&
        batch + 1 < _cursors.length &&
        !_rows.containsKey(batch + 1)) {
      unawaited(_load(batch + 1));
    } else if (offset < _lookAhead &&
        batch > 0 &&
        !_rows.containsKey(batch - 1)) {
      unawaited(_load(batch - 1));
    }
  }

  // A null request starts a new history after a file operation. Retain the
  // visible rows until its first read succeeds, including across a retry.
  Future<void> _load(int? requested) async {
    final request = _pending = Object();
    final batch = requested ?? 0;
    _started = true;
    _requested = requested;
    _failed = false;
    notifyListeners();
    try {
      final rows = await _read(before: _cursors[batch], limit: _batchSize + 1);
      if (_pending != request) return;
      if (requested == null) {
        _newestId = rows.isEmpty ? null : _id(rows.first);
        _count = 0;
        _cursors.length = 1;
        _rows.clear();
        _stale.clear();
      }
      final items = rows.take(_batchSize).toList(growable: false);
      _rows[batch] = items;
      _stale.remove(batch);
      if (batch * _batchSize == _count) {
        _count += items.length;
        if (rows.length > _batchSize) _cursors.add(_id(items.last));
      }
      if (_rows.length > _maxBatches) {
        final farthest = _rows.keys.reduce(
          (a, b) => (a - batch).abs() > (b - batch).abs() ? a : b,
        );
        _rows.remove(farthest);
        _stale.remove(farthest);
      }
    } on Object {
      if (_pending != request) return;
      _failed = true;
    }
    _pending = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _pending = null;
    super.dispose();
  }
}
