import "dart:async";

import "../../application/library_catalog_commit.dart";
import "../../application/library_organization_publication.dart";
import "../../application/library_query_update.dart";
import "../../application/library_workbench_controller.dart";
import "../../application/ports/library_view_preference_store.dart";
import "../../domain/library_models.dart";
import "../../domain/library_organization.dart";
import "../../domain/library_query_snapshot.dart";
import "../../domain/library_rule_albums.dart";
import "../../domain/library_view_preferences.dart";
import "library_browse_workspaces.dart";
import "library_gallery_geometry.dart";
import "library_gallery_position.dart";
import "library_review_query_transition.dart";
import "library_search.dart";

/// Routes explicit search, scope, filter and ordering intent through the one
/// attached query transition. A review queue keeps its own restoration rules.
class LibraryWorkbenchQueries implements LibraryOrganizationProjection {
  LibraryWorkbenchQueries({
    required this.workspaces,
    required this.geometry,
    required this.search,
    required this.canMerge,
    required this.preferenceStore,
    required this.onPreferenceError,
    required LibraryGalleryDuplicateMode preferred,
  }) : _preferredDuplicateMode = preferred,
       _reviewQueryTransition = LibraryReviewQueryTransition(
         readState: geometry.readState,
         updateQuery: geometry.controller.updateQuery,
         positionTransition: geometry.queryTransition,
       );

  final LibraryBrowseWorkspaces workspaces;
  final LibraryGalleryGeometry geometry;
  final LibrarySearch search;
  final bool Function() canMerge;
  final LibraryViewPreferenceStore Function() preferenceStore;
  final void Function(Object) onPreferenceError;
  final LibraryReviewQueryTransition _reviewQueryTransition;
  LibraryGalleryDuplicateMode _preferredDuplicateMode;
  bool _disposed = false;

  LibraryGalleryDuplicateMode get preferredDuplicateMode =>
      _preferredDuplicateMode;

  @override
  Future<bool> retireAlbums(LibraryAlbumRetirement retirement) async {
    await workspaces.retireAlbums(retirement);
    return !_disposed;
  }

  @override
  void Function() prepareAdoption(LibraryGalleryQuery query) =>
      search.prepareAdoption(query);

  Future<void> prepareNavigation(LibraryWorkspace workspace) async {
    if (workspaces.keepsBrowseForSettings(workspace)) {
      return;
    }
    if (search.related ||
        (workspaces.surface.library.query.collection
                is! LibraryRuleCollection &&
            search.active &&
            search.mode == LibrarySearchMode.content)) {
      final result = await search.leaveContent();
      if (!_disposed &&
          workspace.isBrowsing &&
          result != LibraryQueryUpdateOutcome.applied) {
        throw StateError("The previous search scope could not be cleared");
      }
      return;
    }
    search.cancelPending(retireViewport: !workspaces.review.busy);
  }

  Future<LibraryQueryUpdateOutcome> publishSearch(
    LibraryGalleryQuery query, {
    required bool preservePosition,
  }) {
    if (_disposed) return Future.value(LibraryQueryUpdateOutcome.superseded);
    if (workspaces.review.isActive) return _changeReview(query);
    return _publish(query, preserveGalleryPosition: preservePosition);
  }

  Future<LibraryQueryUpdateOutcome> apply(
    LibraryGalleryQuery query, {
    bool preserveGalleryPosition = true,
    bool forceRefresh = false,
  }) async {
    if (_disposed) return LibraryQueryUpdateOutcome.superseded;
    if (workspaces.review.isActive) return _changeReview(query);
    final current = workspaces.surface.library.query;
    final leaving = LibraryRuleCriteria.scopeAfterLeaving(current, query);
    if (search.active && leaving == null) return search.changeScope(query);
    query = leaving ?? query;
    if (current.collection != query.collection ||
        current.rootId != query.rootId ||
        current.folderRelativePath != query.folderRelativePath) {
      search.adopt(query);
    }
    return _publish(
      query,
      preserveGalleryPosition: preserveGalleryPosition,
      forceRefresh: forceRefresh,
    );
  }

  Future<LibraryQueryUpdateOutcome> _changeReview(
    LibraryGalleryQuery query,
  ) async {
    return await workspaces.review.changeQuery(query)
        ? LibraryQueryUpdateOutcome.applied
        : LibraryQueryUpdateOutcome.failed;
  }

  Future<bool> showReviewQuery(
    LibraryGalleryQuery query, {
    LibraryOrganizationTarget? target,
    LibraryGalleryVisiblePosition? position,
  }) async {
    if (_disposed) return false;
    geometry.feedback.retirePrepend();
    final adopt = search.prepareAdoption(query);
    final applied = await _reviewQueryTransition.show(
      query,
      target: target,
      position: position,
    );
    if (_disposed || !applied) return false;
    adopt();
    return true;
  }

  void changeFilter(LibraryGalleryQuery query) {
    if (canMerge()) _preferredDuplicateMode = query.duplicateMode;
    unawaited(
      search.active && !workspaces.review.isActive
          ? search.changeFilters(query)
          : apply(query),
    );
    unawaited(persist(query: query));
  }

  Future<void> retry(LibraryGalleryQuery query) async {
    if (_disposed) return;
    if (workspaces.pendingQuery != null) {
      await workspaces.retry(query);
      return;
    }
    await apply(query, forceRefresh: true);
  }

  Future<LibraryQueryUpdateOutcome> _publish(
    LibraryGalleryQuery query, {
    bool preserveGalleryPosition = true,
    bool forceRefresh = false,
  }) {
    if (!canMerge() && query.duplicateMode != LibraryGalleryDuplicateMode.all) {
      query = query.copyWith(duplicateMode: LibraryGalleryDuplicateMode.all);
    }
    geometry.feedback.retirePrepend();
    final currentQuery = workspaces.surface.library.query;
    final retainsFilterContext =
        preserveGalleryPosition &&
        query.rootId == currentQuery.rootId &&
        query.folderRelativePath == currentQuery.folderRelativePath &&
        query.sortKey == currentQuery.sortKey &&
        query.sortDirection == currentQuery.sortDirection;
    Future<LibraryQueryUpdateOutcome> update(LibraryQueryAnchor? anchor) async {
      final controller = geometry.controller;
      final applied = await controller.updateQuery(
        query,
        anchorLocationId: anchor?.requestedLocationId,
        anchorAssetId: anchor?.assetId,
        anchorGroupKey: anchor?.groupKey,
        fallbackGlobalItemIndex: anchor?.fallbackGlobalItemIndex,
        forceRefresh: forceRefresh,
      );
      return applied
          ? LibraryQueryUpdateOutcome.applied
          : LibraryQueryUpdateOutcome.failed;
    }

    if (retainsFilterContext) {
      return geometry.queryTransition.runFilter(update);
    }
    return geometry.queryTransition.run(
      update,
      preservePosition: preserveGalleryPosition,
    );
  }

  void changeLayoutShape(GalleryLayoutShape value) {
    if (geometry.changeLayout(shape: value)) unawaited(persist());
  }

  void changeThumbnailSize(GalleryThumbnailSize value) {
    if (geometry.changeLayout(size: value)) unawaited(persist());
  }

  void changeSort(LibraryGalleryQuery query) {
    unawaited(apply(query));
    unawaited(persist(query: query));
  }

  Future<void> persist({LibraryGalleryQuery? query}) async {
    if (_disposed) return;
    final currentQuery =
        workspaces.selected == LibraryWorkspace.quality ||
            workspaces.review.isActive
        ? workspaces.galleryQuery
        : query ?? workspaces.surface.library.query;
    try {
      await preferenceStore().saveLibraryViewPreferences(
        LibraryViewPreferences(
          layoutShape: geometry.layoutShape,
          thumbnailSize: geometry.thumbnailSize,
          sortKey: currentQuery.sortKey,
          sortDirection: currentQuery.sortDirection,
          duplicateMode: canMerge()
              ? currentQuery.duplicateMode
              : _preferredDuplicateMode,
          searchMode: search.selectedMode,
        ),
      );
    } on Object catch (error) {
      if (!_disposed) {
        onPreferenceError(error);
      }
    }
  }

  void dispose() {
    _disposed = true;
  }
}
