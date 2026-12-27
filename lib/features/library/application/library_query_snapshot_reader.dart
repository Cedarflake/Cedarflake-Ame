import "package:flutter/foundation.dart";

import "../domain/library_models.dart";
import "library_catalog.dart";
import "library_foreground_reads.dart";
import "library_query_projection.dart";
import "ports/library_catalog.dart";
import "../domain/library_query_snapshot.dart";

class LibraryQuerySnapshotReader {
  const LibraryQuerySnapshotReader(this._catalog) : _refresh = null;

  LibraryQuerySnapshotReader.refresh(
    this._catalog,
    LibraryQueryProjections projections,
  ) : _refresh = projections.beginRead();

  final LibraryCatalog _catalog;
  final LibraryQueryProjectionRead? _refresh;

  static void reportFailure(Object error, {required bool wasSuperseded}) {
    if (!kDebugMode) {
      return;
    }
    final code = error is LibraryCatalogFailure
        ? error.code
        : error.runtimeType.toString();
    debugPrint(
      "[Ame query] outcome=${wasSuperseded ? 'superseded' : 'failed'} code=$code",
    );
  }

  bool canPublishTo(LibraryQueryProjections projections) =>
      _refresh == null || projections.accepts(_refresh);

  Future<LibraryQuerySnapshot?> loadCurrent({
    required LibraryGalleryQuery query,
    required LibraryQueryAnchor? anchor,
    required bool Function() canPublish,
    BigInt? minimumRevision,
  }) async {
    if (!canPublish()) {
      return null;
    }
    try {
      final result = await load(
        query: query,
        anchor: anchor,
        minimumRevision: minimumRevision,
      );
      return canPublish() ? result : null;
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
    Future<LibraryQuerySnapshot> read() => _catalog.loadQuerySnapshot(
      maxItems: libraryCatalogWindow,
      query: query,
      anchor: anchor,
    );
    // Reading back a background publication must not cancel the analysis that produced it.
    final result = _refresh == null
        ? await libraryForegroundReads.run(read)
        : await read();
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
