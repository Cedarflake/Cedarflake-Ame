import "dart:async";

import "../../application/ports/viewer_text_reader.dart";
import "../../domain/library_asset.dart";
import "../../domain/library_photo_index.dart";

/// Owns a single foreground request, independently of library indexing.
class ViewerTextSession {
  ViewerTextSession(this.reader);

  final ViewerTextReader reader;
  ViewerTextRequest? _request;
  bool _closed = false;

  Future<LibraryPhotoText?> recognize(
    LibraryAsset asset, {
    required bool install,
    required void Function(ViewerTextTransfer?) onProgress,
  }) async {
    final request = await reader.openText(asset);
    if (_closed) {
      await request.close();
      return null;
    }
    _request = request;
    if (install) unawaited(_progress(request, onProgress));
    try {
      final result = await request.recognize(install: install);
      return _closed ? null : result;
    } finally {
      if (!_closed) {
        _request = null;
        await request.close();
      }
    }
  }

  Future<void> _progress(
    ViewerTextRequest request,
    void Function(ViewerTextTransfer?) publish,
  ) async {
    while (identical(request, _request)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!identical(request, _request)) return;
      try {
        final value = await request.progress();
        if (identical(request, _request)) publish(value);
        if (value?.ready == true) return;
      } on Object {
        // A failed status read must not interrupt recognition or hide its result.
        if (identical(request, _request)) publish(null);
        return;
      }
    }
  }

  void close() {
    _closed = true;
    final current = _request;
    _request = null;
    if (current != null) unawaited(current.close());
  }
}
