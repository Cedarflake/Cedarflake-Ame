import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_asset.dart";
import "library_source_read_scheduler.dart";
import "ports/external_photos.dart";
import "ports/library_source_reader.dart";
import "ports/viewer_text_reader.dart";

final externalPhotosProvider = Provider<ExternalPhotos>((ref) {
  throw StateError("ExternalPhotos must be bound during application startup");
});

/// The cursor may move while a header is being inspected. Keep the last visible
/// file bound to its own source until the newest request has been admitted.
class ExternalViewer extends ChangeNotifier
    implements LibrarySourceReader, ViewerTextReader {
  ExternalViewer(this._photos);

  final ExternalPhotos _photos;
  late final scheduler = LibrarySourceReadScheduler(reader: this);
  ExternalPhoto? _current;
  ViewerNeighbors? _window;
  int _index = 0;
  int _generation = 0;
  int _folderGeneration = 0;
  String _path = "";
  bool _disposed = false;
  bool _inspecting = false;
  bool _loadingDirectory = false;
  bool _failed = false;
  String? _pendingDirectory;

  LibraryAsset? get asset => _current?.asset;
  String get path => _path;
  bool get failed => _failed;
  int? get count => _window?.total;
  int? get position =>
      _window == null ? null : _window!.firstIndex + _index + 1;
  bool get hasPrevious => _window != null && _index > 0;
  bool get hasNext => _window != null && _index + 1 < _window!.paths.length;

  void open(String path) {
    if (_disposed) return;
    _folderGeneration++;
    _window = null;
    _directoryFailed = false;
    _index = 0;
    _current = null;
    _select(path);
    _loadDirectory(path);
  }

  void step(int delta) {
    final window = _window;
    final next = _index + delta;
    if (window == null || next < 0 || next >= window.paths.length) return;
    _index = next;
    _select(window.paths[next]);
    if ((next < 5 && window.firstIndex > 0) ||
        (window.paths.length - next <= 5 &&
            window.firstIndex + window.paths.length < window.total)) {
      _loadDirectory(_path);
    }
  }

  void retry() => _select(_path);

  void _select(String path) {
    _path = path;
    _generation++;
    _failed = false;
    notifyListeners();
    if (!_inspecting) unawaited(_inspect());
  }

  Future<void> _inspect() async {
    _inspecting = true;
    while (!_disposed) {
      final generation = _generation;
      try {
        final photo = await _photos.inspect(_path);
        if (_disposed || generation != _generation) continue;
        _current = photo;
      } on Object {
        if (_disposed || generation != _generation) continue;
        _current = null;
        _failed = true;
      }
      _inspecting = false;
      notifyListeners();
      return;
    }
  }

  void _loadDirectory(String path) {
    _pendingDirectory = path;
    if (!_loadingDirectory) unawaited(_readDirectories());
  }

  Future<void> _readDirectories() async {
    _loadingDirectory = true;
    while (!_disposed && _pendingDirectory != null) {
      final generation = _folderGeneration;
      final anchor = _pendingDirectory!;
      _pendingDirectory = null;
      try {
        final window = await _photos.neighbors(anchor);
        if (_disposed || generation != _folderGeneration) continue;
        final index = _path == anchor
            ? window.selected
            : window.paths.indexOf(_path);
        if (index < 0 || index >= window.paths.length) continue;
        _window = window;
        _directoryFailed = false;
        _index = index;
        _pendingDirectory = null;
      } on Object {
        // A directory may deny listing while the explicitly opened file is readable.
        if (_disposed || generation != _folderGeneration) continue;
        _directoryFailed = true;
      }
      notifyListeners();
    }
    _loadingDirectory = false;
  }

  bool _directoryFailed = false;
  bool get directoryFailed => _directoryFailed;

  void retryDirectory() {
    _directoryFailed = false;
    _loadDirectory(_path);
    notifyListeners();
  }

  @override
  Future<ViewerTextRequest> openText(LibraryAsset asset) {
    final current = _current;
    if (current != null && identical(asset, current.asset)) {
      if (current.source case final ViewerTextReader reader) {
        return reader.openText(asset);
      }
    }
    throw const LibrarySourceReadFailure(
      "viewer_source_superseded",
      "The image has changed",
    );
  }

  @override
  Future<LibrarySourceReadLease> acquire(LibraryAsset asset) {
    final current = _current;
    if (current == null || !identical(asset, current.asset)) {
      throw const LibrarySourceReadFailure(
        "viewer_source_superseded",
        "The external image is no longer selected",
      );
    }
    return current.source.acquire(asset);
  }

  @override
  void dispose() {
    _disposed = true;
    scheduler.dispose();
    super.dispose();
  }
}
