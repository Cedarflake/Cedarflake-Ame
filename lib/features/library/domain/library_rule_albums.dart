import "library_models.dart";

class LibraryRuleCriteria {
  const LibraryRuleCriteria({required this.query, this.description});

  final LibraryGalleryQuery query;
  final String? description;

  LibraryGalleryQuery open(LibraryRuleAlbum album) => query.copyWith(
    collection: LibraryRuleCollection(
      album,
      query.collection.source,
      description,
    ),
  );

  static LibraryGalleryQuery? scopeAfterLeaving(
    LibraryGalleryQuery current,
    LibraryGalleryQuery requested,
  ) {
    if ((current.collection is! LibraryRuleCollection &&
            current.collection is! LibraryPlacesCollection) ||
        requested.collection == current.collection ||
        requested.collection is LibraryRuleCollection) {
      return null;
    }
    return LibraryGalleryQuery(
      collection: requested.collection,
      rootId: requested.rootId,
      folderRelativePath: requested.folderRelativePath,
      includeDescendants: requested.includeDescendants,
      sortKey: requested.sortKey,
      sortDirection: requested.sortDirection,
      duplicateMode: requested.duplicateMode,
    );
  }

  static LibraryRuleCriteria? capture(
    LibraryGalleryQuery query, {
    String? description,
  }) {
    final source = query.collection.source;
    if (source is LibraryOnThisDayCollection ||
        source is LibraryPersonCollection ||
        query.organizationQueue != null ||
        query.newSinceAdmission != null ||
        query.semanticResults != null && description == null) {
      return null;
    }
    if (query.rootId == null &&
        source is LibraryAllCollection &&
        query.searchText.trim().isEmpty &&
        description == null &&
        !query.metadataFilter.isActive &&
        !query.hasGroupFilter) {
      return null;
    }
    return LibraryRuleCriteria(
      query: query.copyWith(collection: source, semanticResults: null),
      description: description,
    );
  }
}

class LibraryRuleFailure implements Exception {
  const LibraryRuleFailure(this.code);
  final String code;
}
