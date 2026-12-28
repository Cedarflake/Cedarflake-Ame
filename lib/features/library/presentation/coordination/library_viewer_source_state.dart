import "../../domain/library_models.dart";

enum LibraryViewerSourceNotice { changed, missing }

/// Only the first native read for a selection can recover an unopened image.
/// Claim this when the stream starts, never on widget rebuild or manual retry.
class LibraryViewerOpening {
  LibraryViewerOpening(this._onSuperseded);

  Future<void> Function()? _onSuperseded;

  Future<void> Function()? takeRecovery() {
    final recovery = _onSuperseded;
    _onSuperseded = null;
    return recovery;
  }
}

/// Keeps the displayed version until the user accepts a confirmed replacement.
class LibraryViewerSourceState {
  LibraryViewerSourceState(
    this._asset, {
    required Future<void> Function() onSuperseded,
  }) : opening = LibraryViewerOpening(onSuperseded);

  final LibraryViewerOpening opening;
  LibraryAsset _asset;
  LibraryAsset? _replacement;
  LibraryViewerSourceNotice? _notice;

  LibraryAsset get asset => _asset;
  LibraryAsset? get replacement => _replacement;
  LibraryViewerSourceNotice? get notice => _notice;

  void reconcile(LibraryAsset? latest) {
    if (latest == null) {
      _replacement = null;
      _notice = LibraryViewerSourceNotice.missing;
    } else if (latest.sourceGeneration == asset.sourceGeneration &&
        _sameEvidence(latest)) {
      _adopt(latest);
    } else {
      _replacement = latest;
      _notice = LibraryViewerSourceNotice.changed;
    }
  }

  // A second change notification can invalidate the first lease before any
  // bytes were read. Only a fresh, guarded read may use the newer generation.
  bool adoptForFirstRead() {
    final latest = _replacement;
    if (latest == null ||
        latest.sourceGeneration <= asset.sourceGeneration ||
        asset.fileIdentity == null ||
        asset.sourceRevision == null ||
        latest.rootId != asset.rootId ||
        latest.activeScanId != asset.activeScanId ||
        latest.locationId != asset.locationId ||
        latest.sourcePath != asset.sourcePath ||
        !_sameEvidence(latest)) {
      return false;
    }
    _adopt(latest);
    return true;
  }

  void _adopt(LibraryAsset latest) {
    _asset = latest;
    _replacement = null;
    _notice = null;
  }

  bool _sameEvidence(LibraryAsset latest) =>
      latest.assetId == asset.assetId &&
      latest.fileSize == asset.fileSize &&
      latest.modifiedUnixMs == asset.modifiedUnixMs &&
      latest.sourceRevision == asset.sourceRevision &&
      latest.fileIdentity?.scheme == asset.fileIdentity?.scheme &&
      latest.fileIdentity?.value == asset.fileIdentity?.value;
}
