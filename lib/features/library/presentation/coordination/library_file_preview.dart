import "dart:async";

import "package:flutter/foundation.dart";

import "../../application/library_file_selection.dart";
import "../../domain/library_file_operations.dart";

/// The first window establishes the review. Later reads address the same frozen ordinals.
class LibraryFilePreview extends ChangeNotifier {
  LibraryFilePreview(
    this.session, {
    required this.rename,
    required this.count,
    required this.onReviewed,
  });

  static const pageSize = 48;
  final LibraryFileSelectionSession session;
  final bool rename;
  final int count;
  final ValueChanged<String?> onReviewed;

  final _pages = <int, List<LibraryFileNamingExample>>{};
  final _requested = <int>{};
  Timer? _timer;
  int _generation = 0;
  String _pattern = "";
  bool _reading = false;
  int _firstPage = 0;
  int _lastPage = 0;
  bool _reviewed = false;

  void visibleRange(int first, int last) {
    _firstPage = first.clamp(0, count - 1) ~/ pageSize;
    _lastPage = last.clamp(0, count - 1) ~/ pageSize;
  }

  LibraryFileFailure? _failure;
  LibraryFileFailure? get failure => _failure;
  bool get pending => _pattern.isNotEmpty && _failure == null && !_reviewed;

  LibraryFileNamingExample? at(int index) {
    final page = _pages[index ~/ pageSize];
    final slot = index % pageSize;
    return page != null && slot < page.length ? page[slot] : null;
  }

  void edit(String pattern, {bool initial = false, bool typing = false}) {
    _generation++;
    _timer?.cancel();
    _pattern = pattern;
    _reviewed = false;
    _reading = false;
    _pages.clear();
    _requested.clear();
    _failure = null;
    if (!initial) {
      onReviewed(null);
      notifyListeners();
    }
    if (pattern.isEmpty) return;
    if (!typing) {
      unawaited(_read(0));
    } else {
      _timer = Timer(
        const Duration(milliseconds: 160),
        () => unawaited(_read(0)),
      );
    }
  }

  void show(int index) {
    if (index < 0 ||
        index >= count ||
        !_pages.containsKey(0) ||
        _failure != null) {
      return;
    }
    final page = index ~/ pageSize;
    if (_pages.containsKey(page) || !_requested.add(page)) return;
    // During a long scrollbar drag, discard windows that have already left the viewport.
    if (_requested.length > 3) _requested.remove(_requested.first);
    if (!_reading) unawaited(_read(page));
  }

  Future<void> _read(int page) async {
    _reading = true;
    final generation = _generation;
    try {
      final offset = page * pageSize;
      final data = await session.namingExamples(
        _pattern,
        rename: rename,
        after: offset,
        limit: pageSize,
      );
      if (_generation != generation) return;
      if (data.length != (count - offset).clamp(1, pageSize)) {
        throw const LibraryFileFailure(
          "file_template_changed",
          "The file preview is incomplete",
        );
      }
      _pages[page] = data;
      if (_pages.length > 5) {
        _pages.remove(_pages.keys.firstWhere((key) => key != 0));
      }
      if (!_reviewed) {
        for (var visible = _firstPage; visible <= _lastPage; visible++) {
          if (!_pages.containsKey(visible)) _requested.add(visible);
        }
        if (_pages.containsKey(_firstPage) && _pages.containsKey(_lastPage)) {
          _reviewed = true;
          onReviewed(_pattern);
        }
      }
    } on Object catch (error) {
      if (_generation != generation) return;
      _pages.clear();
      _requested.clear();
      _failure = error is LibraryFileFailure
          ? error
          : LibraryFileFailure(
              "file_operation_preparation_failed",
              error.toString(),
            );
      onReviewed(null);
    }
    if (_generation != generation) return;
    _reading = false;
    _requested.remove(page);
    notifyListeners();
    if (_generation == generation && !_reading && _requested.isNotEmpty) {
      unawaited(_read(_requested.last));
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
