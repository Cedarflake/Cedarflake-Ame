import "../../application/library_organization_publication.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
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
  });

  final LibraryReviewSurface surface;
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

  LibraryGalleryQuery? get pendingQuery {
    if (!_selected.isBrowsing ||
        (_selected == _settled && _failed == null && _requested == null)) {
      return null;
    }
    return _failed?.destination == _selected
        ? _failed!.query
        : _saved[_selected]?.browse.query ?? surface.library.query;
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

  Future<void> select(LibraryWorkspace destination) {
    if (_disposed) return Future.value();
    if (destination == LibraryWorkspace.settings && _selected != destination) {
      _settingsVisit = LibrarySettingsVisit(readLocaleName());
    }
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
        surface.library.query.collection is! LibraryAllCollection) {
      _saved[_browsing] = leaving;
    } else {
      _saved.remove(_browsing);
    }
    final saved = _saved[destination];
    if (saved != null) {
      final restored = await surface.showReviewQuery(
        saved.browse.query,
        position: saved.browse.position,
      );
      if (_disposed) return;
      if (!restored) {
        _failed = (destination: destination, query: saved.browse.query);
        return;
      }
      if (!identical(_saved[destination], saved)) {
        final collection = saved.browse.query.collection;
        if (collection is LibraryAlbumCollection) {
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
        return;
      }
      if (saved.ordinary case final ordinary?) {
        if (!review.restoreWorkspace(ordinary)) {
          _failed = (destination: destination, query: saved.browse.query);
          return;
        }
      }
    }
    if (_disposed) return;
    surface.restoreReviewBrowse(saved?.browse ?? _captureBrowse().browse);
    _browsing = destination;
    _settled = destination;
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

  @override
  Future<bool> retireAlbum(String albumId) async {
    _saved.removeWhere(
      (_, saved) =>
          saved.browse.query.collection ==
          LibraryGalleryCollection.album(albumId),
    );
    return !_disposed && await review.retireAlbum(albumId);
  }

  void dispose() {
    _disposed = true;
    _requested = null;
    _failed = null;
    _saved.clear();
  }
}
