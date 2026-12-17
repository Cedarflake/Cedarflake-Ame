import "../../../../src/rust/api/viewer_source.dart" as rust_api;
import "../../../../src/rust/application/viewer_source.dart" as rust_source;
import "../../../../src/rust/domain.dart" as rust_domain;
import "../../../../src/rust/application/viewer_source/external.dart" as native;
import "../../domain/library_models.dart";
import "../../application/ports/external_photos.dart";
import "library_asset_mapping.dart";
import "rust_viewer_text.dart";
import "../../application/ports/viewer_text_reader.dart";
import "../../application/ports/library_foreground_read_activity.dart";
import "../../application/ports/library_source_reader.dart";

class RustLibrarySourceReader implements LibrarySourceReader, ViewerTextReader {
  const RustLibrarySourceReader({required this.foregroundReads})
    : _external = null;

  const RustLibrarySourceReader._forExternal(
    this.foregroundReads,
    this._external,
  );

  final native.ExternalPhoto? _external;

  final LibraryForegroundReadActivity foregroundReads;

  rust_source.ViewerSourceRequest _request(LibraryAsset asset) {
    final revision = asset.sourceRevision;
    return rust_source.ViewerSourceRequest(
      locationId: asset.locationId,
      expectedRootId: asset.rootId,
      expectedScanId: asset.activeScanId,
      expectedSourceRevision: revision == null
          ? null
          : rust_domain.SourceRevisionEvidence(
              scheme: revision.scheme,
              value: revision.value,
            ),
      expectedSourceGeneration: asset.sourceGeneration,
    );
  }

  @override
  Future<ViewerTextRequest> openText(LibraryAsset asset) async =>
      RustViewerTextRequest(
        await rust_api.createViewerTextRecognition(),
        _request(asset),
        _external,
      );

  @override
  Future<LibrarySourceReadLease> acquire(LibraryAsset asset) async {
    final foreground = foregroundReads.acquire();
    try {
      final external = _external;
      final lease = external != null
          ? await rust_api.acquireExternalPhoto(photo: external)
          : await rust_api.acquireViewerSource(request: _request(asset));
      try {
        return _RustSourceReadLease(
          await lease.sourcePath(),
          lease,
          foreground,
        );
      } on Object {
        await lease.close();
        rethrow;
      }
    } on Object catch (error) {
      foreground.close();
      if (error case rust_domain.ScanError(:final code, :final message)) {
        throw LibrarySourceReadFailure(code, message);
      }
      throw LibrarySourceReadFailure(
        "viewer_source_bridge_failed",
        "The original-image reader is unavailable: $error",
      );
    }
  }
}

class _RustSourceReadLease implements LibrarySourceReadLease {
  _RustSourceReadLease(this.sourcePath, this._lease, this._foreground);

  @override
  final String sourcePath;
  final rust_api.ViewerSourceReadLease _lease;
  final LibraryForegroundReadLease _foreground;
  Future<void>? _closing;

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      await _lease.close();
    } finally {
      _foreground.close();
    }
  }
}

class RustExternalPhotos implements ExternalPhotos {
  const RustExternalPhotos(this._foreground);

  final LibraryForegroundReadActivity _foreground;

  @override
  Future<ExternalPhoto> inspect(String path) async {
    final photo = await _read(() => rust_api.inspectExternalPhoto(path: path));
    return (
      asset: mapRustLibraryAsset(photo.asset),
      source: RustLibrarySourceReader._forExternal(_foreground, photo),
    );
  }

  @override
  Future<ViewerNeighbors> neighbors(String path) async {
    final window = await _read(() => rust_api.loadViewerNeighbors(path: path));
    return ViewerNeighbors(
      paths: window.paths,
      selected: window.selected,
      firstIndex: window.firstIndex.toInt(),
      total: window.total.toInt(),
    );
  }

  Future<T> _read<T>(Future<T> Function() operation) async {
    final foreground = _foreground.acquire();
    try {
      return await operation();
    } on rust_domain.ScanError catch (error) {
      throw LibrarySourceReadFailure(error.code, error.message);
    } finally {
      foreground.close();
    }
  }
}
