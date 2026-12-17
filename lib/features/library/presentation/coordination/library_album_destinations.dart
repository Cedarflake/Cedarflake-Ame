import "dart:async";

import "package:flutter/foundation.dart";

import "../../application/library_query_update.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "library_browse_workspaces.dart";
import "library_search.dart";
import "library_slideshow.dart";

/// Owns transitions between album overviews, photo walls and memory playback.
class LibraryAlbumDestinations {
  LibraryAlbumDestinations({
    required this.workspaces,
    required this.canNavigate,
    required this.readMemories,
    required this.search,
    required this.publish,
    required this.open,
  });

  final LibraryBrowseWorkspaces workspaces;
  final bool Function() canNavigate;
  final LibraryOnThisDayCollection Function() readMemories;
  final LibrarySearch search;
  final Future<LibraryQueryUpdateOutcome> Function(
    LibraryGalleryQuery, {
    required bool preserveGalleryPosition,
  })
  publish;
  final void Function(LibraryAsset, {LibraryPlaybackOptions? playback}) open;

  LibraryState get library => workspaces.surface.library;

  bool get _available =>
      canNavigate() &&
      workspaces.selected == LibraryWorkspace.albums &&
      workspaces.pendingQuery == null;

  static bool hasPhotos(LibraryGalleryQuery query) =>
      switch (query.collection) {
        LibraryAllCollection() || LibraryPeopleCollection() => false,
        LibraryPlacesCollection() => query.metadataFilter.place != null,
        LibraryOnThisDayCollection(:final year) => year != null,
        _ => true,
      };

  void showPeople(LibraryPeopleScope collection) => _select(collection);

  void showPlaces() => _select(const LibraryPlacesCollection());

  void _select(LibraryGalleryCollection collection) {
    if (!_available) return;
    final current = library.query;
    final next = LibraryGalleryQuery(
      collection: collection,
      duplicateMode: current.duplicateMode,
    );
    if (collection == current.collection &&
        current.metadataFilter.place == null) {
      return;
    }
    search.adopt(next);
    unawaited(publish(next, preserveGalleryPosition: false));
  }

  void choosePlace(LibraryGalleryQuery query) {
    if (!_available || library.query.collection is! LibraryPlacesCollection) {
      return;
    }
    if (search.active) {
      unawaited(search.changeFilters(query));
    } else {
      unawaited(publish(query, preserveGalleryPosition: false));
    }
  }

  VoidCallback? backAction(LibraryGalleryQuery query) =>
      switch (query.collection) {
        LibraryPlacesCollection() when query.metadataFilter.place != null =>
          showPlaces,
        LibraryOnThisDayCollection(:final year) when year != null =>
          () => unawaited(showMemories(readMemories())),
        _ => null,
      };

  Future<void> showMemories(
    LibraryOnThisDayCollection collection, {
    String? entryId,
    LibraryPlaybackOptions? playback,
  }) async {
    if (!_available) {
      return;
    }
    final current = library.query;
    final previous = current.collection;
    if (previous == collection || collection.forYear(null) != readMemories()) {
      return;
    }
    final continuing =
        previous is LibraryOnThisDayCollection &&
        previous.today == collection.today &&
        previous.year == collection.year;
    final query = continuing
        ? current.copyWith(collection: collection)
        : LibraryGalleryQuery(
            collection: collection,
            duplicateMode: current.duplicateMode,
          );
    if (!continuing) search.adopt(query);
    final outcome = await publish(query, preserveGalleryPosition: continuing);
    if (entryId == null && playback == null) return;
    if (!_available ||
        outcome != LibraryQueryUpdateOutcome.applied ||
        library.query.collection != collection) {
      return;
    }
    final asset = entryId == null
        ? library.assets.firstOrNull
        : library.assets
              .where((photo) => photo.galleryEntryId == entryId)
              .firstOrNull;
    if (asset != null) open(asset, playback: playback);
  }
}
