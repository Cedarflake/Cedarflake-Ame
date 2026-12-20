import "dart:async";

import "package:flutter/foundation.dart";

/// Keeps the visible records until the requested page has been read.
class LibraryFileHistoryWindow<T> extends ChangeNotifier {
  LibraryFileHistoryWindow(this._read, this._id);

  static const pageSize = 40;
  final Future<List<T>> Function({required BigInt? before, required int limit})
  _read;
  final BigInt Function(T) _id;
  List<T> _items = const [];
  BigInt? _before;
  BigInt? _earlier;
  BigInt? _requested;
  Object? _pending;
  bool _started = false;
  bool _failed = false;

  List<T> get items => _items;
  BigInt? get before => _before;
  bool get failed => _failed;
  bool get loading => _pending != null;
  bool get canGoEarlier => !loading && _earlier != null;
  bool get canGoLatest => !loading && _before != null;

  void open() {
    if (!_started) unawaited(_load(null));
  }

  void latest() {
    if (canGoLatest) unawaited(_load(null));
  }

  void earlier() {
    if (canGoEarlier) unawaited(_load(_earlier));
  }

  void retry() {
    if (_failed) unawaited(_load(_requested));
  }

  void refresh({bool latest = false}) {
    if (_started) unawaited(_load(latest ? null : _requested));
  }

  Future<void> _load(BigInt? before) async {
    final request = _pending = Object();
    _started = true;
    _requested = before;
    _failed = false;
    notifyListeners();
    try {
      // Probe one extra row without advancing past it on the next read.
      final rows = await _read(before: before, limit: pageSize + 1);
      if (_pending != request) return;
      _items = rows.take(pageSize).toList(growable: false);
      _before = before;
      _earlier = rows.length > pageSize ? _id(_items.last) : null;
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
