import "../../../../src/rust/api/viewer_source.dart" as bridge;
import "../../../../src/rust/application/viewer_source.dart" as source;
import "../../../../src/rust/application/viewer_source/external.dart"
    as standalone;
import "../../../../src/rust/domain.dart" show ScanError;
import "../../../../src/rust/domain/photo_index.dart" as model;
import "../../application/ports/viewer_text_reader.dart";
import "../../domain/library_photo_index.dart";

LibraryPhotoText mapPhotoText(model.PhotoText data) => (
  lines: [
    for (final line in data.lines)
      LibraryPhotoLine(
        text: line.text,
        left: line.left,
        top: line.top,
        right: line.right,
        bottom: line.bottom,
        cuts: line.cuts,
        vertical: line.vertical,
      ),
  ],
  skipped: data.issue != null,
);

class RustViewerTextRequest implements ViewerTextRequest {
  RustViewerTextRequest(this._reader, this._source, this._external);

  final bridge.ViewerTextRecognition _reader;
  final source.ViewerSourceRequest _source;
  final standalone.ExternalPhoto? _external;
  Future<void>? _closing;

  @override
  Future<LibraryPhotoText> recognize({required bool install}) async {
    try {
      final result = switch (_external) {
        final photo? => await _reader.recognizeExternal(
          photo: photo,
          install: install,
        ),
        null => await _reader.recognizeLibrary(
          request: _source,
          install: install,
        ),
      };
      return mapPhotoText(result);
    } on ScanError catch (error) {
      if (!install && error.code == "photo_index_models_missing") {
        throw const ViewerTextModelMissing();
      }
      rethrow;
    }
  }

  @override
  Future<ViewerTextTransfer> progress() async {
    final (received, total, ready) = await _reader.downloadProgress();
    return (received: received.toInt(), total: total.toInt(), ready: ready);
  }

  @override
  Future<void> close() => _closing ??= _cancel();

  Future<void> _cancel() async {
    try {
      await _reader.cancel();
    } finally {
      _reader.dispose();
    }
  }
}
