import "../domain/library_models.dart";
import "../domain/library_query_activity.dart";
import "../domain/library_rule_albums.dart";
import "library_root_consolidation.dart";

/// Resolve a committed change against the visible scope on each read attempt.
sealed class LibraryCatalogCommit {
  const LibraryCatalogCommit();

  LibraryGalleryQuery target(LibraryGalleryQuery current);
  bool retires(LibraryGalleryQuery query) => false;

  LibraryQueryActivity? activityAfter(LibraryQueryActivity current) =>
      current is LibraryQueryFailed && retires(current.requestedQuery)
      ? const LibraryQueryIdle()
      : null;
}

final class LibraryRootsConsolidated extends LibraryCatalogCommit {
  const LibraryRootsConsolidated(this.consolidation);

  final LibraryRootConsolidation consolidation;

  @override
  LibraryGalleryQuery target(LibraryGalleryQuery current) =>
      resolveConsolidatedRootQuery(current, consolidation);
}

final class LibraryAlbumRetirement extends LibraryCatalogCommit {
  LibraryAlbumRetirement(Iterable<String> albumIds)
    : ids = Set.unmodifiable(albumIds);

  final Set<String> ids;

  @override
  bool retires(LibraryGalleryQuery query) {
    final source = query.collection.source;
    return source is LibraryAlbumCollection && ids.contains(source.albumId);
  }

  @override
  LibraryGalleryQuery target(LibraryGalleryQuery current) {
    if (!retires(current)) return current;
    final gallery = current.copyWith(
      collection: const LibraryGalleryCollection.library(),
      rootId: null,
      folderRelativePath: null,
    );
    return LibraryRuleCriteria.scopeAfterLeaving(current, gallery) ?? gallery;
  }
}
