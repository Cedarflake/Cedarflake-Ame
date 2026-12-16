import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";

import "../../application/library_photo_index_controller.dart";
import "../../domain/library_asset.dart";
import "../../domain/library_photo_index.dart";

enum LibraryTextNotice { select, empty, reading, failed, copied, copyError }

class LibraryPhotoTextSelection extends ChangeNotifier {
  LibraryPhotoTextSelection(this.index, this._copyText) {
    index?.addListener(_progress);
  }
  final LibraryPhotoIndexController? index;
  final Future<void> Function(String value) _copyText;
  LibraryTextNotice notice = LibraryTextNotice.reading;
  bool active = false;
  bool _resolved = false;
  bool _disposed = false;
  int _epoch = 0;
  int _cleared = 0;
  bool _reading = false;
  bool _again = false;
  ({String id, BigInt generation})? _asset;
  String _query = "";
  List<LibraryPhotoLine> lines = const [];
  Set<int> selection = const {};
  Set<int> matches = const {};
  bool get canCopy => lines.isNotEmpty;

  void update(LibraryAsset asset, String? query) {
    final id = (id: asset.locationId, generation: asset.sourceGeneration);
    if (id == _asset && query == _query) return;
    _asset = query == null ? null : id;
    _query = query ?? "";
    _reset();
    if (_query.isNotEmpty) unawaited(_read());
  }

  void _reset() {
    _epoch++;
    _cleared = index?.erased ?? 0;
    lines = const [];
    matches = const {};
    selection = const {};
    active = false;
    _resolved = false;
    notice = LibraryTextNotice.reading;
  }

  Future<void> enter() async {
    final owner = index;
    final asset = _asset;
    if (owner == null || asset == null) return;
    active = true;
    notifyListeners();
    if (_resolved) return;
    await _read();
    if (_disposed || asset != _asset || _resolved || !active) return;
    await owner.prioritize(asset.id);
  }

  void leave() {
    active = false;
    selection = const {};
    notice = lines.isNotEmpty ? LibraryTextNotice.select : notice;
    notifyListeners();
  }

  void _progress() {
    if (_disposed) return;
    if (index?.erased != _cleared) {
      _reset();
      notifyListeners();
    } else if (active && !_resolved) {
      unawaited(_read());
    }
  }

  Future<void> _read() async {
    final asset = _asset;
    final owner = index;
    if (asset == null || owner == null || _disposed) return;
    if (_reading) {
      _again = true;
      return;
    }
    _reading = true;
    final epoch = _epoch;
    try {
      final result = await owner.text(asset.id, asset.generation);
      if (_disposed || epoch != _epoch) return;
      if (result == null) {
        notice = owner.status.active
            ? LibraryTextNotice.reading
            : LibraryTextNotice.failed;
      } else {
        lines = result.lines;
        _resolved = !result.skipped;
        matches = matchedLines(lines, _query);
        notice = result.skipped
            ? LibraryTextNotice.failed
            : lines.isEmpty
            ? LibraryTextNotice.empty
            : LibraryTextNotice.select;
      }
      notifyListeners();
    } on Object {
      if (!_disposed && epoch == _epoch) {
        notice = LibraryTextNotice.failed;
        notifyListeners();
      }
    } finally {
      _reading = false;
      if (_again && !_disposed) {
        _again = false;
        unawaited(_read());
      }
    }
  }

  static Set<int> matchedLines(List<LibraryPhotoLine> lines, String query) {
    final term = query.toLowerCase().trim();
    if (term.isEmpty) return const {};
    final texts = lines.map((line) => line.text.toLowerCase()).toList();
    final full = texts.join(" ");
    final result = <int>{};
    var match = full.indexOf(term);
    var start = 0;
    for (var i = 0; i < texts.length && match >= 0; i++) {
      final end = start + texts[i].length;
      while (match >= 0 && match + term.length <= start) {
        match = full.indexOf(term, match + 1);
      }
      if (match >= 0 && match < end) result.add(i);
      start = end + 1;
    }
    return result;
  }

  void select(Set<int> rows) {
    selection = rows;
    notice = LibraryTextNotice.select;
    notifyListeners();
  }

  void selectAll() => select(lines.asMap().keys.toSet());
  Future<void> copy() async {
    if (!active || lines.isEmpty) return;
    final epoch = _epoch;
    final text = [
      for (final (i, line) in lines.indexed)
        if (selection.isEmpty || selection.contains(i)) line.text,
    ].join("\n");
    LibraryTextNotice next;
    try {
      await _copyText(text);
      next = LibraryTextNotice.copied;
    } on Object {
      next = LibraryTextNotice.copyError;
    }
    if (!_disposed && epoch == _epoch && active) {
      notice = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    index?.removeListener(_progress);
    super.dispose();
  }
}
