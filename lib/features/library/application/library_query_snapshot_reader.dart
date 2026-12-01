import "../domain/library_models.dart";
import "library_catalog.dart";
import "library_foreground_reads.dart";
import "ports/library_catalog.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";
import "library_query_projection_cache.dart";

class LibraryQuerySnapshotReader {
  LibraryQuerySnapshotReader(this._catalog);

  final LibraryCatalog _catalog;
  final _projections = LibraryQueryProjectionCache();
  bool _disposed = false;

  void retain(LibraryState state) {
    if (!_disposed) _projections.retainState(state);
  }

  void dispose() {
    _disposed = true;
    _projections.clear();
  }

  Future<LibraryQuerySnapshot?> loadCurrent({
    required LibraryGalleryQuery query,
    required LibraryQueryAnchor? anchor,
    required bool Function() canPublish,
    BigInt? minimumRevision,
    bool reuseProjection = false,
  }) async {
    if (!canPublish()) {
      return null;
    }
    try {
      if (reuseProjection && anchor == null) {
        final projection = _projections.find(query);
        if (projection != null &&
            (minimumRevision == null ||
                projection.timeline.revision >= minimumRevision)) {
          final page = await libraryForegroundReads.run(
            () => _catalog.load(maxItems: libraryCatalogWindow, query: query),
          );
          if (!canPublish()) return null;
          final reused = projection.withCurrentPage(page);
          if (reused != null) {
            if (!_disposed) _projections.retainSnapshot(query, reused);
            return reused;
          }
        }
      }
      final result = await _load(
        query: query,
        anchor: anchor,
        minimumRevision: minimumRevision,
      );
      if (!canPublish()) return null;
      if (!_disposed) _projections.retainSnapshot(query, result);
      return result;
    } on Object {
      if (!canPublish()) {
        return null;
      }
      rethrow;
    }
  }

  Future<LibraryQuerySnapshot> load({
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
    BigInt? minimumRevision,
  }) async {
    final result = await _load(
      query: query,
      anchor: anchor,
      minimumRevision: minimumRevision,
    );
    if (!_disposed) _projections.retainSnapshot(query, result);
    return result;
  }

  Future<LibraryQuerySnapshot> _load({
    required LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor,
    BigInt? minimumRevision,
  }) async {
    final result = await libraryForegroundReads.run(
      () => _catalog.loadQuerySnapshot(
        maxItems: libraryCatalogWindow,
        query: query,
        anchor: anchor,
      ),
    );
    final snapshot = result.snapshot;
    final layout = result.layoutManifest;
    if (snapshot.revision != result.timeline.revision ||
        snapshot.queryId != result.timeline.queryId ||
        (layout != null &&
            (layout.revision != snapshot.revision ||
                layout.queryId != snapshot.queryId ||
                layout.itemCount != result.timeline.totalItems))) {
      throw const LibraryCatalogFailure(
        code: "catalog_query_snapshot_invalid",
        message:
            "The catalog query returned inconsistent page and timeline evidence",
      );
    }
    if (minimumRevision != null && snapshot.revision < minimumRevision) {
      throw const LibraryCatalogFailure(
        code: "catalog_revision_stale",
        message: "The catalog revision has not reached the requested refresh",
      );
    }
    return result;
  }
}
