import "dart:async";

import "../../application/library_index_filters.dart";
import "../../application/library_organization_publication.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_rule_albums.dart";
import "../../domain/library_state.dart";
import "library_browse_session.dart";
import "library_duplicate_workspace.dart";
import "library_organization_mode.dart";
import "library_settings_visit.dart";
import "library_workspace_visit.dart";

/// Publishes the selected shell immediately. Only the latest visit can attach a
/// session to the viewport after search cleanup and review retirement.
class LibraryBrowseWorkspaces implements LibraryOrganizationProjection {
  LibraryBrowseWorkspaces({
    required this.surface,
    required this.review,
    required this.publish,
    required this.readLocaleName,
    this.prepareNavigation,
    this.cancelPendingRead,
    this.quality,
  });

  final LibraryReviewSurface surface;
  final LibraryPhotoIndexController? quality;
  final LibraryOrganizationMode review;
  final void Function(LibraryWorkspace) publish;
  final String Function() readLocaleName;
  final Future<void> Function(LibraryWorkspace)? prepareNavigation;
  final void Function()? cancelPendingRead;
  final _gallery = LibraryBrowseSession(LibraryWorkspace.gallery);
  final _albums = LibraryBrowseSession(LibraryWorkspace.albums);
  final _quality = LibraryBrowseSession(LibraryWorkspace.quality);
  final _reviewSession = LibraryBrowseSession(LibraryWorkspace.review);
  late final _sessions = [_gallery, _albums, _quality, _reviewSession];
  late LibraryBrowseSession? _attached = _gallery;
  LibraryWorkspace _settled = LibraryWorkspace.gallery;
  LibraryWorkspace _selected = LibraryWorkspace.gallery;
  LibrarySettingsVisit? _settingsVisit;
  LibraryWorkspaceVisit? _pending;
  Completer<void>? _switching;
  bool _disposed = false;

  LibraryWorkspace get selected => _selected;

  LibraryBrowseSession? _session(LibraryWorkspace workspace) =>
      switch (workspace) {
        LibraryWorkspace.gallery => _gallery,
        LibraryWorkspace.albums => _albums,
        LibraryWorkspace.quality => _quality,
        LibraryWorkspace.review => _reviewSession,
        LibraryWorkspace.duplicates ||
        LibraryWorkspace.settings ||
        LibraryWorkspace.fileHistory => null,
      };

  LibraryGalleryQuery get galleryQuery => _attached == _gallery
      ? surface.library.query
      : _gallery.retained?.query ?? const LibraryGalleryQuery();

  LibraryReviewBrowseState _target(LibraryBrowseSession session) =>
      session.destination(
        galleryQuery,
        quality?.status ?? const LibraryIndexProgress(LibraryIndexStage.off),
      );

  LibraryGalleryQuery? get pendingQuery {
    final session = _session(_selected);
    if (session == null) return null;
    final failed = session.failure;
    if (failed != null) return failed.requestedQuery;
    if (_pending == null) return null;
    if (session == _attached && (_selected == _settled || review.isActive)) {
      return null;
    }
    return _target(session).query;
  }

  LibraryState presentGallery(LibraryState current) {
    final query = pendingQuery;
    if (query == null) return current;
    final failed = _session(_selected)?.failure;
    final enteringReview =
        _selected == LibraryWorkspace.review && current.query == galleryQuery;
    if (failed == null && (query == current.query || enteringReview)) {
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
      timeRead: LibraryTimeRead.none,
      isLoadingVisibleRange: false,
      queryActivity: failed ?? LibraryQueryLoading(query),
    );
  }

  bool keepsBrowseForSettings(LibraryWorkspace destination) =>
      destination == LibraryWorkspace.settings ||
      (destination == _attached?.workspace &&
          _settingsVisit?.languageChanged == true);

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
    final previous = _pending;
    final running = _switching;
    if (running != null && previous?.destination == destination) {
      return running.future;
    }
    final completion = running ?? Completer<void>();
    _switching = completion;
    _session(_selected)?.cancel();
    _pending = LibraryWorkspaceVisit(destination, _session(destination));
    _selected = destination;
    publish(destination);
    previous?.retire(surface, cancelPendingRead);
    if (running == null) completion.complete(_drain());
    return completion.future;
  }

  Future<void> _drain() async {
    try {
      while (!_disposed && _pending != null) {
        final visit = _pending!;
        final settings = _settingsVisit;
        final prepare = prepareNavigation;
        String? preparationFailure;
        if (visit.destination != _settled && prepare != null) {
          try {
            await visit.prepare(surface, prepare);
          } on Object catch (error) {
            if (visit.retired) continue;
            if (visit.session == null) rethrow;
            preparationFailure = error.toString();
          }
        }
        if (visit.retired) continue;
        await review.switchWorkspace(() async {
          if (visit.retired) return;
          final session = visit.session;
          final failure = preparationFailure;
          if (failure != null && session != null) {
            session.begin(_target(session));
            session.fail(failure);
          } else {
            await _show(visit);
          }
          if (visit.retired) return;
          _pending = null;
          if (session?.failure == null) _settled = visit.destination;
        });
        if (visit.destination != LibraryWorkspace.settings &&
            identical(_settingsVisit, settings)) {
          _settingsVisit = null;
        }
      }
    } finally {
      _switching = null;
    }
  }

  Future<void> _show(LibraryWorkspaceVisit visit) async {
    final session = visit.session;
    if (session == null) return;
    final destination = visit.destination;
    if (session == _attached &&
        (destination == _settled ||
            review.isActive ||
            keepsBrowseForSettings(destination))) {
      return;
    }

    // Detach once. A failed, retired or replaced read must never recapture
    // another session's provisional rows as the outgoing workspace.
    _attached?.suspend(surface.captureBrowse(), destination: destination);
    _attached = null;
    if (review.isActive) review.suspendWorkspace();

    while (!visit.retired) {
      final target = _target(session);
      session.begin(target);
      if (session.needsAdmission) {
        try {
          final boundary = await visit.admissionBoundary(
            review.service.admissionBoundary,
          );
          if (visit.retired || boundary == null) return;
          session.admit(boundary);
        } on Object catch (error) {
          if (!visit.retired) session.fail(error.toString());
          return;
        }
        continue;
      }

      bool restored;
      try {
        restored =
            _canReuse(target, destination) ||
            await visit.restore(surface, target);
      } on Object catch (error) {
        if (visit.retired) return;
        if (session.opening?.query != target.query) continue;
        session.fail(error.toString());
        return;
      }
      if (visit.retired) return;
      // Settings or an album retirement can replace the requested scope while
      // the read is underway. Only a different scope requires another read.
      final latest = session.opening;
      if (latest == null || latest.query != target.query) continue;
      if (!restored || surface.library.query != latest.query) {
        final activity = surface.library.queryActivity;
        session.fail(
          activity is LibraryQueryFailed &&
                  activity.requestedQuery == latest.query
              ? activity.message
              : "The requested workspace could not be restored",
        );
        return;
      }
      if (session == _reviewSession && !review.restoreWorkspace()) {
        session.fail("The requested review queue could not be restored");
        return;
      }
      _attached = session;
      surface.restoreReviewBrowse(latest);
      session.clear();
      return;
    }
  }

  bool _canReuse(
    LibraryReviewBrowseState target,
    LibraryWorkspace destination,
  ) {
    final current = surface.library;
    if (current.query != target.query ||
        current.queryActivity is! LibraryQueryIdle) {
      return false;
    }
    if (destination == LibraryWorkspace.albums &&
        target.query.collection is LibraryAllCollection) {
      return true;
    }
    return _settingsVisit?.languageChanged == true &&
        destination != LibraryWorkspace.review;
  }

  Future<bool> retry(LibraryGalleryQuery query) async {
    if (_disposed || _session(_selected)?.failure?.requestedQuery != query) {
      return false;
    }
    await select(_selected);
    return true;
  }

  LibraryGalleryQuery forgetIndex(LibraryPhotoIndex kind) =>
      updateScopes((query) => query.withoutIndex(kind));

  LibraryGalleryQuery updateScopes(
    LibraryGalleryQuery Function(LibraryGalleryQuery) update,
  ) {
    for (final session in _sessions) {
      session.updateScopes(update);
    }
    final updatingReview = review.adjustScopes(update);
    final current = surface.library.query;
    if (updatingReview) return current;
    return _attached?.adjustQuery(current, update) ?? current;
  }

  LibraryGalleryQuery forgetPeople() => updateScopes((query) {
    if (query.collection is! LibraryPersonCollection) return query;
    return LibraryGalleryQuery(
      collection: const LibraryPeopleCollection(),
      duplicateMode: query.duplicateMode,
    );
  });

  Future<void> retireRoot(String rootId) =>
      _retireWhere((query) => query.rootId == rootId);

  @override
  Future<bool> retireAlbum(String albumId) async {
    if (_disposed) return false;
    final album = LibraryAlbumCollection(albumId);
    await _retireWhere((query) => query.collection.source == album);
    if (_disposed) return false;
    final current = surface.library.query;
    if (current.collection.source != album) return true;

    final gallery = current.copyWith(
      collection: const LibraryGalleryCollection.library(),
      rootId: null,
      folderRelativePath: null,
    );
    final next =
        LibraryRuleCriteria.scopeAfterLeaving(current, gallery) ?? gallery;
    final applied = await surface.showReviewQuery(next);
    return !_disposed &&
        (applied || surface.library.query.collection.source != album);
  }

  Future<void> _retireWhere(bool Function(LibraryGalleryQuery) matches) async {
    if (_disposed) return;
    final selected = _session(_selected);
    final failed = selected?.failure;
    for (final session in _sessions) {
      session.retireWhere(
        matches,
        displayed: session == _attached ? surface.library.query : null,
      );
    }
    if (failed != null && selected?.failure == null) {
      await select(_selected);
    }
  }

  void dispose() {
    _disposed = true;
    _pending?.retire(surface, null);
    _pending = null;
    _attached = null;
    for (final session in _sessions) {
      session.clear();
    }
  }
}
