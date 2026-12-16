import "dart:async";

import "package:flutter/foundation.dart";

import "../../application/library_photo_index_controller.dart";
import "../../application/ports/viewer_text_reader.dart";
import "../../domain/library_asset.dart";
import "../../domain/library_photo_index.dart";
import "library_photo_text_geometry.dart";
import "viewer_text_session.dart";

enum LibraryTextNotice {
  select,
  empty,
  reading,
  download,
  failed,
  copied,
  copyError,
}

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
  LibraryAsset? _asset;
  String _query = "";
  Future<void>? _pending;
  ViewerTextReader? _waitingReader;
  bool get _waitingForIndex => _waitingReader != null;
  bool _changed = false;
  ViewerTextSession? _session;
  ViewerTextTransfer? transfer;
  bool _install = false;
  bool get installing => _install && !(transfer?.ready ?? false);
  int? get downloadProgress {
    final current = transfer;
    if (!installing || current == null || current.total == 0) return null;
    return (current.received * 100 ~/ current.total).clamp(0, 100);
  }

  List<LibraryPhotoLine> lines = const [];
  Set<int> selection = const {};
  LibraryTextSpan? span;
  Set<int> matches = const {};

  bool get canCopy => lines.isNotEmpty;

  void update(LibraryAsset asset, String? query) {
    final current = _asset;
    if (current?.locationId == asset.locationId &&
        current?.sourceGeneration == asset.sourceGeneration &&
        current?.sourceRevision == asset.sourceRevision &&
        (index != null || identical(current, asset)) &&
        (query ?? "") == _query) {
      _asset = asset;
      return;
    }
    _asset = asset;
    _query = query ?? "";
    _reset();
    if (_query.isNotEmpty) unawaited(_read());
  }

  void _reset() {
    _stop();
    _cleared = index?.erased ?? 0;
    lines = const [];
    matches = const {};
    _resolved = false;
    notice = LibraryTextNotice.reading;
  }

  void _stop() {
    _epoch++;
    _session?.close();
    _session = null;
    _pending = null;
    _waitingReader = null;
    _changed = false;
    transfer = null;
    _install = false;
    selection = const {};
    span = null;
    active = false;
  }

  Future<void> enter({ViewerTextReader? reader, bool install = false}) async {
    final asset = _asset;
    if (asset == null || _disposed || _session != null) return;
    final epoch = _epoch;
    active = true;
    _install = install;
    if (!_resolved) notice = LibraryTextNotice.reading;
    notifyListeners();
    if (_resolved) return;
    final owner = index;
    if (owner != null) {
      await _read();
      if (_disposed || epoch != _epoch || !active || _session != null) return;
      if (_resolved) {
        _install = false;
        notifyListeners();
        return;
      }
      if (!install &&
          reader != null &&
          owner.enabled &&
          owner.status.stage == LibraryIndexStage.reading &&
          notice != LibraryTextNotice.failed) {
        _waitingReader = reader;
        await owner.prioritize(asset.locationId);
        if (epoch == _epoch &&
            !_resolved &&
            owner.status.stage != LibraryIndexStage.reading) {
          await _read();
        }
        return;
      }
    }
    if (reader == null) {
      _install = false;
      notice = LibraryTextNotice.failed;
      notifyListeners();
      return;
    }
    await _recognize(asset, reader, epoch, install);
  }

  Future<void> _recognize(
    LibraryAsset asset,
    ViewerTextReader reader,
    int epoch,
    bool install,
  ) async {
    final session = _session = ViewerTextSession(reader);
    if (notice != LibraryTextNotice.reading) {
      notice = LibraryTextNotice.reading;
      notifyListeners();
    }
    try {
      final result = await session.recognize(
        asset,
        install: install,
        onProgress: (value) {
          if (_disposed || epoch != _epoch || transfer == value) return;
          transfer = value;
          notifyListeners();
        },
      );
      if (_disposed || epoch != _epoch || result == null) return;
      _show(result);
    } on ViewerTextModelMissing {
      if (epoch == _epoch) notice = LibraryTextNotice.download;
    } on Object {
      if (epoch == _epoch) notice = LibraryTextNotice.failed;
    } finally {
      if (!_disposed && epoch == _epoch) {
        _session = null;
        transfer = null;
        _install = false;
        notifyListeners();
      }
    }
  }

  void leave() {
    if (index == null) {
      _reset();
    } else {
      _stop();
      if (lines.isNotEmpty) notice = LibraryTextNotice.select;
    }
    notifyListeners();
  }

  void _progress() {
    if (_disposed) return;
    if (index?.erased != _cleared) {
      _reset();
      notifyListeners();
    } else if (_waitingForIndex && active && !_resolved) {
      if (_pending != null) {
        _changed = true;
      } else {
        unawaited(_read());
      }
    }
  }

  Future<void> _read() {
    final epoch = _epoch;
    return _pending ??= _load(epoch).whenComplete(() {
      if (_epoch != epoch) return;
      _pending = null;
      if (_changed && !_disposed && !_resolved && _waitingForIndex) {
        _changed = false;
        unawaited(_read());
      }
    });
  }

  Future<void> _load(int epoch) async {
    final asset = _asset;
    final owner = index;
    if (asset == null || owner == null || _disposed) return;
    try {
      final result = await owner.text(asset.locationId, asset.sourceGeneration);
      if (_disposed || epoch != _epoch) return;
      if (result != null) {
        _show(result);
      } else if (_waitingReader case final reader?
          when owner.status.stage != LibraryIndexStage.reading) {
        _waitingReader = null;
        await _recognize(asset, reader, epoch, false);
        return;
      } else {
        notice = LibraryTextNotice.reading;
      }
    } on Object {
      if (_disposed || epoch != _epoch) return;
      _waitingReader = null;
      notice = LibraryTextNotice.failed;
    }
    notifyListeners();
  }

  void _show(LibraryPhotoText result) {
    _waitingReader = null;
    lines = result.lines;
    _resolved = !result.skipped;
    matches = matchedLines(lines, _query);
    notice = result.skipped
        ? LibraryTextNotice.failed
        : lines.isEmpty
        ? LibraryTextNotice.empty
        : LibraryTextNotice.select;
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
    span = null;
    selection = rows;
    notice = LibraryTextNotice.select;
    notifyListeners();
  }

  void selectSpan(LibraryTextSpan value) {
    if (span == value) return;
    span = value;
    selection = {value.row};
    notice = LibraryTextNotice.select;
    notifyListeners();
  }

  void selectAll() {
    if (active && lines.isNotEmpty) select(lines.asMap().keys.toSet());
  }

  Future<void> copy() async {
    if (!active || lines.isEmpty) return;
    final epoch = _epoch;
    final partial = span;
    final text = partial == null
        ? [
            for (final (i, line) in lines.indexed)
              if (selection.isEmpty || selection.contains(i)) line.text,
          ].join("\n")
        : lines[partial.row].text.substring(partial.start, partial.end);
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
    _stop();
    index?.removeListener(_progress);
    super.dispose();
  }
}
