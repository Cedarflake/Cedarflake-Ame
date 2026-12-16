import "../domain/library_analysis_settings.dart";
import "../domain/library_models.dart";
import "../domain/library_gallery_group.dart";

/// Transient query scopes follow the feature without rewriting a saved album rule.
class LibraryAnalysisRefresh {
  const LibraryAnalysisRefresh(this.event, this.preferred);
  final LibraryAnalysisEvent event;
  final LibraryGalleryDuplicateMode preferred;

  LibraryGalleryQuery apply(LibraryGalleryQuery query) {
    final kind = event.feature;
    final clearing = event.change == LibraryAnalysisChange.clear;
    if (kind == LibraryAnalysisFeature.exact) {
      final mode = event.change == LibraryAnalysisChange.enable
          ? preferred
          : LibraryGalleryDuplicateMode.all;
      if (mode != query.duplicateMode) {
        query = query.copyWith(duplicateMode: mode);
      }
    }
    if (!clearing) return query;
    if (kind == LibraryAnalysisFeature.search &&
        query.semanticResults != null) {
      if (query.collection is LibraryRuleCollection) {
        return LibraryGalleryQuery(
          sortKey: query.sortKey,
          sortDirection: query.sortDirection,
          duplicateMode: query.duplicateMode,
        );
      }
      return query.copyWith(searchText: "", semanticResults: null);
    }
    if (query.collection is LibraryRuleCollection) return query;
    if (kind == LibraryAnalysisFeature.exact &&
            query.groupFilter == LibraryGalleryGroupFilter.exact ||
        kind == LibraryAnalysisFeature.similar &&
            query.groupFilter == LibraryGalleryGroupFilter.similar) {
      return query.copyWith(
        groupFilter: LibraryGalleryGroupFilter.unrestricted,
      );
    }
    return query;
  }

  bool refreshes(LibraryGalleryQuery query) => switch (event.feature) {
    LibraryAnalysisFeature.smart =>
      query.collection.source is LibrarySmartAlbumCollection,
    LibraryAnalysisFeature.exact =>
      query.groupFilter == LibraryGalleryGroupFilter.exact,
    LibraryAnalysisFeature.similar =>
      query.groupFilter == LibraryGalleryGroupFilter.similar,
    LibraryAnalysisFeature.search => false,
  };
}
