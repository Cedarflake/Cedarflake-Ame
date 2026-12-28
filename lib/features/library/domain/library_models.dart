import "library_asset.dart";
import "library_gallery_group.dart";
import "library_metadata_filter.dart";
import "library_gallery_collection.dart";
import "library_organization_queue.dart";
import "library_root_consolidation.dart";
import "library_scroll_section.dart";
import "library_semantic_search.dart";

export "library_asset.dart";
export "library_metadata_filter.dart";
export "library_gallery_collection.dart";
export "library_organization_queue.dart";
export "library_root_consolidation.dart";
export "library_scroll_section.dart";

class LibraryRoot {
  const LibraryRoot({
    required this.id,
    required this.path,
    required this.displayPath,
    required this.createdUnixMs,
    required this.assetCount,
    required this.issueCount,
    this.activeScanId,
    this.availability = LibraryRootAvailability.unknown,
    this.availabilityMessage,
  });

  final String id;
  final String path;
  final String displayPath;
  final String? activeScanId;
  final int createdUnixMs;
  final int assetCount;
  final int issueCount;
  final LibraryRootAvailability availability;
  final String? availabilityMessage;

  LibraryRoot withAvailability(LibraryRootAvailability current) {
    if (current == availability) return this;
    return LibraryRoot(
      id: id,
      path: path,
      displayPath: displayPath,
      activeScanId: activeScanId,
      createdUnixMs: createdUnixMs,
      assetCount: assetCount,
      issueCount: issueCount,
      availability: current,
    );
  }
}

enum LibraryRootAvailability {
  unknown,
  available,
  missing,
  inaccessible,
  offline,
}

class LibrarySnapshot {
  const LibrarySnapshot({
    required this.catalogPath,
    required this.revision,
    required this.queryId,
    required this.roots,
    required this.assets,
    this.previousCursor,
    this.nextCursor,
    this.queryAnchorResolution,
  });

  final String catalogPath;
  final BigInt revision;
  final String queryId;
  final List<LibraryRoot> roots;
  final List<LibraryAsset> assets;
  final LibraryCatalogCursor? previousCursor;
  final LibraryCatalogCursor? nextCursor;
  final LibraryQueryAnchorResolution? queryAnchorResolution;
}

class LibraryQueryAnchorResolution {
  const LibraryQueryAnchorResolution({
    required this.requestedLocationId,
    required this.windowStartItemOffset,
    this.locationId,
    this.ordinal,
  });

  final String requestedLocationId;
  final String? locationId;
  final int? ordinal;
  final int windowStartItemOffset;

  bool get didResolve => locationId != null && ordinal != null;
}

class LibraryCatalogCursor {
  const LibraryCatalogCursor({
    required this.revision,
    required this.queryId,
    required this.primaryMissing,
    required this.primaryText,
    required this.primaryNumber,
    required this.rootId,
    required this.locationId,
    this.groupKey,
  });

  final BigInt revision;
  final String queryId;
  final bool primaryMissing;
  final String primaryText;
  final int primaryNumber;
  final String rootId;
  final String locationId;
  final LibraryGalleryGroupKey? groupKey;
}

enum LibraryGallerySortKey {
  captureTime,
  createdTime,
  modifiedTime,
  fileName,
  libraryAdmission,
}

enum LibraryGallerySortDirection { ascending, descending }

enum LibraryGalleryDuplicateMode { all, merged }

class LibraryGalleryQuery {
  const LibraryGalleryQuery({
    this.collection = const LibraryGalleryCollection.library(),
    this.organizationQueue,
    this.newSinceAdmission,
    this.rootId,
    this.folderRelativePath,
    this.includeDescendants = true,
    this.searchText = "",
    this.semanticResults,
    this.metadataFilter = const LibraryMetadataFilter(),
    this.sortKey = LibraryGallerySortKey.captureTime,
    this.sortDirection = LibraryGallerySortDirection.descending,
    this.duplicateMode = LibraryGalleryDuplicateMode.all,
    this.groupFilter = LibraryGalleryGroupFilter.unrestricted,
  });

  static const Object _unchanged = Object();

  final LibraryGalleryCollection collection;
  final LibraryOrganizationQueue? organizationQueue;
  final BigInt? newSinceAdmission;
  final String? rootId;
  final String? folderRelativePath;
  final bool includeDescendants;
  final String searchText;
  final LibrarySemanticResults? semanticResults;
  final LibraryMetadataFilter metadataFilter;
  final LibraryGallerySortKey sortKey;
  final LibraryGallerySortDirection sortDirection;
  final LibraryGalleryDuplicateMode duplicateMode;
  final LibraryGalleryGroupFilter groupFilter;

  bool get hasGroupFilter =>
      groupFilter != LibraryGalleryGroupFilter.unrestricted;

  bool get isChronological =>
      semanticResults == null &&
      sortKey != LibraryGallerySortKey.fileName &&
      sortKey != LibraryGallerySortKey.libraryAdmission;

  bool get requiresMergedDuplicates =>
      hasGroupFilter ||
      organizationQueue != null ||
      collection.source is LibraryAlbumCollection ||
      collection.source is LibrarySmartAlbumCollection;

  bool get foldsDuplicates =>
      requiresMergedDuplicates ||
      duplicateMode == LibraryGalleryDuplicateMode.merged;

  LibraryGalleryQuery withSortKey(LibraryGallerySortKey value) {
    if (value == sortKey) return this;
    return copyWith(
      sortKey: value,
      sortDirection: value == LibraryGallerySortKey.fileName
          ? LibraryGallerySortDirection.ascending
          : LibraryGallerySortDirection.descending,
    );
  }

  LibraryGalleryQuery copyWith({
    LibraryGalleryCollection? collection,
    Object? organizationQueue = _unchanged,
    Object? newSinceAdmission = _unchanged,
    Object? rootId = _unchanged,
    Object? folderRelativePath = _unchanged,
    bool? includeDescendants,
    String? searchText,
    Object? semanticResults = _unchanged,
    LibraryMetadataFilter? metadataFilter,
    LibraryGallerySortKey? sortKey,
    LibraryGallerySortDirection? sortDirection,
    LibraryGalleryDuplicateMode? duplicateMode,
    LibraryGalleryGroupFilter? groupFilter,
  }) {
    return LibraryGalleryQuery(
      collection: collection ?? this.collection,
      organizationQueue: organizationQueue == _unchanged
          ? this.organizationQueue
          : organizationQueue as LibraryOrganizationQueue?,
      newSinceAdmission: newSinceAdmission == _unchanged
          ? this.newSinceAdmission
          : newSinceAdmission as BigInt?,
      rootId: rootId == _unchanged ? this.rootId : rootId as String?,
      folderRelativePath: folderRelativePath == _unchanged
          ? this.folderRelativePath
          : folderRelativePath as String?,
      includeDescendants: includeDescendants ?? this.includeDescendants,
      searchText: searchText ?? this.searchText,
      semanticResults: semanticResults == _unchanged
          ? this.semanticResults
          : semanticResults as LibrarySemanticResults?,
      metadataFilter: metadataFilter ?? this.metadataFilter,
      sortKey: sortKey ?? this.sortKey,
      sortDirection: sortDirection ?? this.sortDirection,
      duplicateMode: duplicateMode ?? this.duplicateMode,
      groupFilter: groupFilter ?? this.groupFilter,
    );
  }

  @override
  int get hashCode => Object.hash(
    collection,
    organizationQueue,
    newSinceAdmission,
    rootId,
    folderRelativePath,
    includeDescendants,
    searchText,
    semanticResults,
    metadataFilter,
    sortKey,
    sortDirection,
    duplicateMode,
    groupFilter,
  );

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LibraryGalleryQuery &&
            collection == other.collection &&
            organizationQueue == other.organizationQueue &&
            newSinceAdmission == other.newSinceAdmission &&
            rootId == other.rootId &&
            folderRelativePath == other.folderRelativePath &&
            includeDescendants == other.includeDescendants &&
            searchText == other.searchText &&
            semanticResults == other.semanticResults &&
            metadataFilter == other.metadataFilter &&
            sortKey == other.sortKey &&
            sortDirection == other.sortDirection &&
            duplicateMode == other.duplicateMode &&
            groupFilter == other.groupFilter;
  }
}

class LibraryTimeBucket {
  const LibraryTimeBucket({
    required this.itemCount,
    required this.aspectRatioSum,
    this.monthKey,
  });

  final String? monthKey;
  final int itemCount;
  final double aspectRatioSum;

  bool get isUnknown => monthKey == null;
}

class LibraryTimeline {
  const LibraryTimeline({
    required this.revision,
    required this.queryId,
    required this.totalItems,
    int? totalSourceItems,
    required this.buckets,
    this.scrollSections = const [],
  }) : totalSourceItems = totalSourceItems ?? totalItems;

  final BigInt revision;
  final String queryId;
  final int totalItems;
  final int totalSourceItems;
  final List<LibraryTimeBucket> buckets;
  final List<LibraryScrollSection> scrollSections;
}

class LibraryTimeAnchor {
  const LibraryTimeAnchor({
    required this.revision,
    required this.queryId,
    required this.itemOffset,
    this.monthKey,
  });

  final BigInt revision;
  final String queryId;
  final int itemOffset;
  final String? monthKey;
}

class LibraryIssue {
  const LibraryIssue({required this.code, required this.message, this.path});

  final String code;
  final String message;
  final String? path;
}

class RecoverableLibraryScan {
  const RecoverableLibraryScan({
    required this.scanId,
    required this.rootPath,
    required this.displayRootPath,
    required this.previewEdge,
    required this.visitedEntries,
    required this.acceptedItems,
    required this.issueCount,
    this.itemLimit,
    this.entryLimit,
  });

  final String scanId;
  final String rootPath;
  final String displayRootPath;
  final int? itemLimit;
  final int? entryLimit;
  final int previewEdge;
  final int visitedEntries;
  final int acceptedItems;
  final int issueCount;
}

sealed class LibraryScanUpdate {
  const LibraryScanUpdate();
}

class LibraryScanAlreadyCovered extends LibraryScanUpdate {
  const LibraryScanAlreadyCovered({
    required this.scanId,
    required this.rootId,
    required this.relativePath,
  });

  final String scanId;
  final String rootId;
  final String relativePath;
}

class LibraryScanStarted extends LibraryScanUpdate {
  const LibraryScanStarted({
    required this.scanId,
    required this.rootPath,
    this.itemLimit,
    this.entryLimit,
  });

  final String scanId;
  final String rootPath;
  final int? itemLimit;
  final int? entryLimit;
}

class LibraryScanProgress extends LibraryScanUpdate {
  const LibraryScanProgress({
    required this.visitedEntries,
    required this.acceptedItems,
    required this.issueCount,
  });

  final int visitedEntries;
  final int acceptedItems;
  final int issueCount;
}

class LibraryScanFinalizing extends LibraryScanUpdate {
  const LibraryScanFinalizing({
    required this.validatedItems,
    required this.totalItems,
    required this.visitedEntries,
    required this.acceptedItems,
    required this.issueCount,
  });

  final int validatedItems;
  final int totalItems;
  final int visitedEntries;
  final int acceptedItems;
  final int issueCount;
}

class LibraryAssetDiscovered extends LibraryScanUpdate {
  const LibraryAssetDiscovered(this.asset);

  final LibraryAsset asset;
}

class LibraryIssueDiscovered extends LibraryScanUpdate {
  const LibraryIssueDiscovered(this.issue);

  final LibraryIssue issue;
}

class LibraryScanCompleted extends LibraryScanUpdate {
  const LibraryScanCompleted({
    required this.assetCount,
    required this.issueCount,
    required this.catalogPath,
    required this.wasLimited,
    this.rootConsolidation,
  });

  final int assetCount;
  final int issueCount;
  final String catalogPath;
  final bool wasLimited;
  final LibraryRootConsolidation? rootConsolidation;
}

class LibraryScanCancelled extends LibraryScanUpdate {
  const LibraryScanCancelled({
    required this.acceptedItems,
    required this.issueCount,
  });

  final int acceptedItems;
  final int issueCount;
}

class LibraryScanPaused extends LibraryScanUpdate {
  const LibraryScanPaused({
    required this.visitedEntries,
    required this.acceptedItems,
    required this.issueCount,
  });

  final int visitedEntries;
  final int acceptedItems;
  final int issueCount;
}

class LibraryScanStale extends LibraryScanUpdate {
  const LibraryScanStale({
    required this.acceptedItems,
    required this.issueCount,
  });

  final int acceptedItems;
  final int issueCount;
}

class LibraryScanFailed extends LibraryScanUpdate {
  const LibraryScanFailed({required this.code, required this.message});

  final String code;
  final String message;
}

class LibraryScanFailure implements Exception {
  const LibraryScanFailure({required this.code, required this.message});

  final String code;
  final String message;

  @override
  String toString() => "$code: $message";
}
