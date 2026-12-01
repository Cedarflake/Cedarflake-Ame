import "../domain/gallery_layout_manifest.dart";
import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";

/// Retains two query layouts, never pages or authority to publish them.
class LibraryQueryProjectionCache {
  static const _maximumEntries = 2;
  static const _maximumBytes = 64 * 1024 * 1024;
  final Map<LibraryGalleryQuery, LibraryRetainedQueryProjection> _entries = {};

  LibraryRetainedQueryProjection? find(LibraryGalleryQuery query) =>
      _entries[query];

  void retainState(LibraryState state) {
    _retain(
      state.query,
      state.catalogPath,
      state.catalogRevision,
      state.queryId,
      state.timeline,
      state.layoutManifest,
      state.organizationCounts,
    );
  }

  void retainSnapshot(LibraryGalleryQuery query, LibraryQuerySnapshot result) {
    _retain(
      query,
      result.snapshot.catalogPath,
      result.snapshot.revision,
      result.snapshot.queryId,
      result.timeline,
      result.layoutManifest,
      result.organizationCounts,
    );
  }

  void _retain(
    LibraryGalleryQuery query,
    String? catalogPath,
    BigInt? revision,
    String queryId,
    LibraryTimeline? timeline,
    LibraryGalleryLayoutManifest? layout,
    LibraryOrganizationCounts? counts,
  ) {
    if (catalogPath == null || revision == null) return;
    if (_entries.values.any(
      (entry) =>
          entry.catalogPath == catalogPath &&
          entry.timeline.revision > revision,
    )) {
      return;
    }
    _entries.removeWhere(
      (_, entry) =>
          entry.catalogPath != catalogPath ||
          entry.timeline.revision != revision,
    );
    _entries.remove(query);
    if (timeline == null ||
        layout == null ||
        timeline.revision != revision ||
        timeline.queryId != queryId ||
        layout.revision != revision ||
        layout.queryId != queryId ||
        layout.itemCount != timeline.totalItems ||
        (query.organizationQueue != null && counts == null)) {
      return;
    }
    final entry = LibraryRetainedQueryProjection(
      catalogPath,
      timeline,
      layout,
      counts,
    );
    if (entry.estimatedBytes > _maximumBytes) return;
    _entries[query] = entry;
    while (_entries.length > _maximumEntries ||
        _entries.values.fold(0, (sum, value) => sum + value.estimatedBytes) >
            _maximumBytes) {
      _entries.remove(_entries.keys.first);
    }
  }

  void clear() => _entries.clear();
}

class LibraryRetainedQueryProjection {
  const LibraryRetainedQueryProjection(
    this.catalogPath,
    this.timeline,
    this.layout,
    this.organizationCounts,
  );

  final String catalogPath;
  final LibraryTimeline timeline;
  final LibraryGalleryLayoutManifest layout;
  final LibraryOrganizationCounts? organizationCounts;

  int get estimatedBytes =>
      layout.primitiveByteLength +
      timeline.buckets.length * 128 +
      timeline.scrollSections.fold(
        0,
        (sum, section) => sum + 64 + section.key.length * 2,
      );

  LibraryQuerySnapshot? withCurrentPage(LibrarySnapshot page) {
    if (page.catalogPath != catalogPath ||
        page.revision != timeline.revision ||
        page.queryId != timeline.queryId) {
      return null;
    }
    return LibraryQuerySnapshot(
      snapshot: page,
      timeline: timeline,
      layoutManifest: layout,
      organizationCounts: organizationCounts,
    );
  }
}
