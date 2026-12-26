import "../../application/library_organization_publication.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_quality_scope.dart";
import "gallery_selection.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../../application/library_index_filters.dart";
import "../../domain/library_state.dart";
import "library_duplicate_workspace.dart";
import "library_organization_mode.dart";
import "library_settings_visit.dart";

typedef _WorkspaceBrowse = ({
  LibraryReviewBrowseState browse,
  LibraryReviewBrowseState? ordinary,
});

/// Shares one gallery while retaining each browsing destination's context.
class LibraryBrowseWorkspaces implements LibraryOrganizationProjection {
  LibraryBrowseWorkspaces({
    required this.surface,
    required this.review,
    required this.publish,
    required this.readLocaleName,
    this.prepareNavigation,
    this.quality,
  });

  final LibraryReviewSurface surface;
  final LibraryPhotoIndexController? quality;
  final LibraryOrganizationMode review;
  final void Function(LibraryWorkspace) publish;
  final String Function() readLocaleName;
  final Future<void> Function(LibraryWorkspace)? prepareNavigation;
  final Map<LibraryWorkspace, _WorkspaceBrowse> _saved = {};
  LibraryWorkspace _browsing = LibraryWorkspace.gallery;
  LibraryWorkspace _settled = LibraryWorkspace.gallery;
  LibraryWorkspace _selected = LibraryWorkspace.gallery;
  LibrarySettingsVisit? _settingsVisit;
  LibraryWorkspace? _requested;
  ({LibraryWorkspace destination, LibraryGalleryQuery query})? _failed;
  Future<void>? _switching;
  bool _disposed = false;

  LibraryWorkspace get selected => _selected;

  LibraryGalleryQuery get galleryQuery => _browsing == LibraryWorkspace.gallery
      ? surface.library.query
      : _saved[LibraryWorkspace.gallery]?.browse.query ??
            const LibraryGalleryQuery();

  _WorkspaceBrowse _qualityBrowse() {
    final previous = _saved[LibraryWorkspace.quality]?.browse;
    final query = LibraryQualityScope.open(
      base: galleryQuery,
      progress:
          quality?.status ?? const LibraryIndexProgress(LibraryIndexStage.off),
      previous: previous?.query,
    );
    return (
      browse: LibraryReviewBrowseState(
        query: query,
        selection: GallerySelection.empty(""),
        isSelecting: false,
        position: previous?.query == query ? previous?.position : null,
      ),
      ordinary: null,
    );
  }

  LibraryGalleryQuery? get pendingQuery {
    if (!_selected.isBrowsing ||
        (_selected == _settled && _failed == null && _requested == null)) {
      return null;
    }
    return _failed?.destination == _selected
        ? _failed!.query
        : _selected == LibraryWorkspace.quality
        ? _qualityBrowse().browse.query
        : _saved[_selected]?.browse.query ??
              (_selected == LibraryWorkspace.review
                  ? galleryQuery
                  : surface.library.query);
  }

  LibraryState presentGallery(LibraryState current) {
    final query = pendingQuery;
    if (query == null) return current;
    final failed = _failed?.destination == _selected;
    if (query == current.query && !failed) {
      return current.copyWith(queryActivity: LibraryQueryLoading(query));
    }
    return current.copyWith(
      query: query,
      queryId: "",
      catalogRevision: null,
      assets: const [],
      timeline: null,
      layoutManifest: null,
      organizationSummary: null,
      previousCursor: null,
      nextCursor: null,
      activeTimeAnchor: null,
      queryAnchorResolution: null,
      windowStartItemOffset: 0,
      isLoadingPage: false,
      isLoadingPreviousPage: false,
      isLoadingTimeAnchor: false,
      isLoadingVisibleRange: false,
      queryActivity: failed
          ? LibraryQueryFailed(
              requestedQuery: query,
              message: current.queryActivity is LibraryQueryFailed
                  ? (current.queryActivity as LibraryQueryFailed).message
                  : "The requested workspace could not be restored",
            )
          : LibraryQueryLoading(query),
    );
  }

  bool keepsBrowseForSettings(LibraryWorkspace destination) =>
      destination == LibraryWorkspace.settings ||
      (destination == _browsing && _settingsVisit?.languageChanged == true);

  void observeLocale(String localeName) {
    if (_selected == LibraryWorkspace.settings) {
      _settingsVisit?.observeLocale(localeName);
    }
  }

  LibraryDuplicateView? _groupChoice;

  Future<void> showGroupList(LibraryDuplicateView view) {
    _groupChoice = view;
    return select(LibraryWorkspace.duplicates);
  }

  LibraryDuplicateView? takeGroupChoice() {
    final choice = _groupChoice;
    _groupChoice = null;
    return choice;
  }

  Future<void> select(LibraryWorkspace destination) {
    if (_disposed) return Future.value();
    if (destination == LibraryWorkspace.settings && _selected != destination) {
      _settingsVisit = LibrarySettingsVisit(readLocaleName());
    }
    if (destination != LibraryWorkspace.duplicates) _groupChoice = null;
    _requested = destination;
    _selected = destination;
    publish(destination);
    return _switching ??= _drain();
  }

  Future<void> _drain() async {
    try {
      while (!_disposed && _requested != null) {
        final next = _requested!;
        _requested = null;
        final prepare = prepareNavigation;
        if (next != _settled && prepare != null) await prepare(next);
        if (_disposed) return;
        if (_requested != null) continue;
        final settingsVisit = _settingsVisit;
        await review.switchWorkspace(
          () => _disposed || _requested != null ? Future.value() : _show(next),
        );
        if (!_disposed &&
            _requested == null &&
            next == LibraryWorkspace.review &&
            _failed == null &&
            !review.isActive) {
          await review.enter();
        }
        if (next != LibraryWorkspace.settings &&
            identical(_settingsVisit, settingsVisit)) {
          _settingsVisit = null;
        }
      }
    } finally {
      _switching = null;
    }
  }

  Future<void> _show(LibraryWorkspace destination) async {
    _failed = null;
    if (!destination.isBrowsing) {
      _settled = destination;
      return;
    }
    final retainsActiveGallery =
        destination == _browsing &&
        (review.isActive || keepsBrowseForSettings(destination));
    if (destination == _settled || retainsActiveGallery) {
      _settled = destination;
      return;
    }
    final leaving = _captureBrowse();
    if (review.isActive) {
      await review.leaveWorkspace();
      if (_disposed) return;
      if (review.isActive) {
        final ordinary = review.ordinaryQuery;
        if (ordinary != null) {
          _failed = (destination: destination, query: ordinary);
        }
        return;
      }
    }
    if (_browsing == LibraryWorkspace.gallery ||
        _browsing == LibraryWorkspace.quality ||
        leaving.ordinary != null ||
        surface.library.query.collection is! LibraryAllCollection) {
      _saved[_browsing] = leaving;
    } else {
      _saved.remove(_browsing);
    }
    // First entry borrows the gallery's folder scope. Later visits resume the
    // separate review queue without replacing the ordinary gallery snapshot.
    final entering = destination == LibraryWorkspace.review;
    final fromQuality =
        _browsing == LibraryWorkspace.quality &&
        destination == LibraryWorkspace.albums;
    final source = (entering || fromQuality) && !_saved.containsKey(destination)
        ? LibraryWorkspace.gallery
        : destination;
    var saved = destination == LibraryWorkspace.quality
        ? _qualityBrowse()
        : _saved[source];
    while (saved != null) {
      final returning =
          _browsing == LibraryWorkspace.review &&
          destination == LibraryWorkspace.gallery;
      final reusing =
          (entering || returning) &&
          saved.browse.query == surface.library.query;
      final restored =
          reusing ||
          await surface.showReviewQuery(
            saved.browse.query,
            position: saved.browse.position,
          );
      if (_disposed) return;
      if (destination != LibraryWorkspace.quality) {
        final latest = _saved[source];
        if (latest == null) {
          await _restoreAfterRemoval(destination, saved.browse.query);
          return;
        }
        // Settings can rebuild every snapshot during a read. Only a changed
        // query needs new rows. Keep the outgoing workspace captured once.
        final changed = latest.browse.query != saved.browse.query;
        saved = latest;
        if (changed) continue;
      }
      if (!restored) {
        _failed = (destination: destination, query: saved.browse.query);
        return;
      }
      if (saved.ordinary case final ordinary?) {
        final restore = entering
            ? _saved[LibraryWorkspace.gallery]?.browse ?? ordinary
            : ordinary;
        if (!review.restoreWorkspace(restore)) {
          _failed = (destination: destination, query: saved.browse.query);
          return;
        }
      }
      break;
    }
    if (_disposed) return;
    surface.restoreReviewBrowse(saved?.browse ?? _captureBrowse().browse);
    _browsing = destination;
    _settled = destination;
  }

  Future<void> _restoreAfterRemoval(
    LibraryWorkspace destination,
    LibraryGalleryQuery removed,
  ) async {
    final collection = removed.collection.source;
    if (collection is! LibraryAlbumCollection) return;
    final retired = await review.retireAlbum(collection.albumId);
    if (_disposed) return;
    if (retired) {
      _browsing = destination;
      _settled = destination;
    } else if (surface.library.queryActivity case LibraryQueryFailed(
      :final requestedQuery,
    )) {
      _failed = (destination: destination, query: requestedQuery);
    }
  }

  _WorkspaceBrowse _captureBrowse() {
    final current = surface.captureBrowse();
    if (review.isActive) {
      return (browse: current, ordinary: review.ordinaryBrowse);
    }
    return (
      browse: LibraryReviewBrowseState(
        query: current.query,
        selection: current.selection.clear(),
        isSelecting: false,
        position:
            _selected == LibraryWorkspace.quality ||
                _browsing == LibraryWorkspace.quality
            ? current.position
            : null,
      ),
      ordinary: null,
    );
  }

  Future<bool> retry(LibraryGalleryQuery query) async {
    final failed = _failed;
    if (_disposed || failed == null || failed.query != query) return false;
    await select(failed.destination);
    return true;
  }

  LibraryGalleryQuery forgetIndex(LibraryPhotoIndex kind) =>
      updateScopes((query) => query.withoutIndex(kind));

  LibraryGalleryQuery updateScopes(
    LibraryGalleryQuery Function(LibraryGalleryQuery) update,
  ) {
    LibraryGalleryQuery adjust(
      LibraryWorkspace destination,
      LibraryGalleryQuery query,
    ) {
      final next = update(query);
      return destination == LibraryWorkspace.quality
          ? LibraryQualityScope.retain(query, next)
          : next;
    }

    _saved.updateAll(
      (workspace, saved) => (
        browse: saved.browse.adjusted((query) => adjust(workspace, query)),
        ordinary: saved.ordinary?.adjusted(update),
      ),
    );
    review.adjustOrdinary(update);
    if (_failed case final failed?) {
      _failed = (
        destination: failed.destination,
        query: adjust(failed.destination, failed.query),
      );
    }
    return adjust(_browsing, surface.library.query);
  }

  LibraryGalleryQuery forgetPeople() => updateScopes((query) {
    if (query.collection is! LibraryPersonCollection) return query;
    return LibraryGalleryQuery(
      collection: const LibraryPeopleCollection(),
      duplicateMode: query.duplicateMode,
    );
  });

  @override
  Future<bool> retireAlbum(String albumId) async {
    final source = LibraryGalleryCollection.album(albumId);
    _saved.removeWhere(
      (_, saved) =>
          saved.browse.query.collection.source == source ||
          saved.ordinary?.query.collection.source == source,
    );
    final failed = _failed;
    if (failed != null && failed.query.collection.source == source) {
      _failed = null;
      if (!_disposed && _selected == failed.destination) {
        await select(failed.destination);
      }
    }
    return !_disposed && await review.retireAlbum(albumId);
  }

  void dispose() {
    _disposed = true;
    _requested = null;
    _failed = null;
    _saved.clear();
  }
}
