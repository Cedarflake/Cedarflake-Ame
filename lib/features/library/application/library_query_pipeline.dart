import "dart:async";

import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";
import "library_browse_admission.dart";
import "library_catalog_commit.dart";
import "library_catalog_projection.dart";
import "library_catalog_publication.dart";
import "library_query_projection.dart";
import "library_query_refresh.dart";
import "library_query_snapshot_reader.dart";
import "library_query_transition.dart";
import "library_viewport_store.dart";
import "ports/library_catalog.dart";

/// Owns query replacement, including cancellation back to the retained baseline.
class LibraryQueryPipeline {
  LibraryQueryPipeline(this._catalog, this._store, this._retireWindow);

  final LibraryCatalog _catalog;
  final LibraryViewportStore _store;
  final void Function() _retireWindow;
  final _publications = LibraryCatalogPublicationCoordinator();
  final projections = LibraryQueryProjections();
  late final coordinator = LibraryQueryRefreshCoordinator(
    _publications,
    projections,
  );
  late final projection = LibraryCatalogProjection(
    _catalog,
    _store,
    coordinator,
    projections,
    _retireWindow,
  );
  final _queryTransition = LibraryQueryTransition();
  late final _foregroundSnapshots = LibraryQuerySnapshotReader(_catalog);

  LibraryState get _state => _store.state;
  set _state(LibraryState value) => _store.emit(value);

  bool get replacing => _queryTransition.currentFor(_store.generation) != null;
  bool retireTransition() => _queryTransition.retire();

  void dispose() {
    retireTransition();
    coordinator.dispose();
    projections.dispose();
    _publications.dispose();
  }

  void supersedeExternalRequests() {
    // Leaving a screen can retire its queries, never an exclusive removal.
    if (!_publications.isReserved) _retireExternalRequests();
  }

  void _retireExternalRequests() {
    coordinator.invalidate();
    final transition = _queryTransition.currentFor(_store.generation);
    _queryTransition.retire();
    _store.replaceWindow();
    _retireWindow();
    if (_store.disposed) return;
    if (transition != null) {
      _state = transition.restore(_state);
      return;
    }
    final current = _state;
    final loadingInitialTimeline =
        current.isLoadingTimeline && !current.isCommittedRemovalReloadPending;
    if (current.isRefreshingQuery || loadingInitialTimeline) {
      _state = current.copyWith(
        queryActivity: current.isRefreshingQuery
            ? const LibraryQueryIdle()
            : current.queryActivity,
        isLoadingTimeline: false,
      );
    }
  }

  LibraryCatalogPublicationLease? reserveCatalogPublication() {
    final lease = _publications.reserve();
    if (lease != null) {
      _retireExternalRequests();
    }
    return lease;
  }

  void releaseCatalogPublication(LibraryCatalogPublicationLease lease) {
    _publications.release(lease);
  }

  Future<bool> refreshCurrentQuery({LibraryCatalogCommit? change}) async {
    try {
      return await projection.committed(change: change);
    } on Object catch (error) {
      LibraryQuerySnapshotReader.reportFailure(error, wasSuperseded: false);
      return false;
    }
  }

  LibraryQueryIntent prepareDirectorySelection() {
    supersedeExternalRequests();
    return coordinator.captureUserIntent();
  }

  Future<LibraryQueryUpdateOutcome> selectCoveredFolder(
    LibraryScanAlreadyCovered folder,
    LibraryQueryIntent intent,
  ) => coordinator.runForIntent(
    intent,
    () => projections.publish(
      (_) => _updateQueryWithOutcome(
        _normalize(
          _state.query.copyWith(
            rootId: folder.rootId,
            folderRelativePath: folder.relativePath,
            includeDescendants: true,
          ),
        ),
      ),
      preservePosition: false,
    ),
  );

  Future<bool> update(
    LibraryGalleryQuery query, {
    LibraryQueryAnchor? anchor,
    bool forceRefresh = false,
    bool showRefreshingStatus = true,
  }) async {
    if (_store.disposed || _publications.isReserved) return false;
    final normalized = _normalize(query);
    // Refused and unchanged requests do not supersede a running seek or
    // cancel the initial read that is still pairing a page with its timeline.
    if (!forceRefresh && !replacing && normalized == _state.query) {
      coordinator.retireDeferredSelection();
      _ensureTimeline();
      return true;
    }
    if (!LibraryBrowseAdmission(_state).canChangeScope) return false;
    final outcome = await coordinator.runUser(
      () => _updateQueryWithOutcome(
        normalized,
        anchor: anchor,
        forceRefresh: forceRefresh,
        showRefreshingStatus: showRefreshingStatus,
      ),
    );
    return outcome == LibraryQueryUpdateOutcome.applied;
  }

  void _ensureTimeline() {
    if (_state.timeline == null && _state.timeNavigationErrorMessage == null) {
      unawaited(loadInitialTimeline());
    }
  }

  static LibraryGalleryQuery _normalize(LibraryGalleryQuery query) =>
      query.copyWith(
        folderRelativePath: query.folderRelativePath
            ?.replaceAll("\\", "/")
            .replaceAll(RegExp(r"^/+|/+$"), ""),
        searchText: query.searchText.trim(),
        metadataFilter: query.metadataFilter.normalized,
      );

  Future<LibraryQueryUpdateOutcome> _updateQueryWithOutcome(
    LibraryGalleryQuery normalized, {
    LibraryQueryAnchor? anchor,
    bool forceRefresh = false,
    bool showRefreshingStatus = true,
  }) async {
    if (_store.disposed) {
      return LibraryQueryUpdateOutcome.superseded;
    }
    if (_publications.isReserved) {
      return LibraryQueryUpdateOutcome.busy;
    }
    final currentTransition = _queryTransition.currentFor(_store.generation);
    if (!forceRefresh && normalized == _state.query) {
      if (currentTransition != null) {
        _retireWindow();
        _store.replaceWindow();
        _queryTransition.finish(currentTransition);
        _state = currentTransition.restore(_state);
      }
      _ensureTimeline();
      return LibraryQueryUpdateOutcome.applied;
    }
    if (!LibraryBrowseAdmission(_state).canChangeScope) {
      return LibraryQueryUpdateOutcome.busy;
    }
    _retireWindow();
    final priorGeneration = _store.generation;
    final requestGeneration = _store.replaceWindow();
    final transition = _queryTransition.begin(
      generation: requestGeneration,
      previousGeneration: priorGeneration,
      currentState: _state,
    );
    _state = _state.copyWith(
      queryActivity: showRefreshingStatus
          ? LibraryQueryLoading(normalized)
          : _state.queryActivity,
      isLoadingTimeline: true,
      pageErrorMessage: null,
      previousPageErrorMessage: null,
      timeNavigationErrorMessage: null,
    );
    bool canPublish() => _store.accepts(requestGeneration);
    try {
      final result = await _store.reads.queries.run(
        () => _foregroundSnapshots.loadCurrent(
          query: normalized,
          anchor: anchor,
          canPublish: canPublish,
        ),
      );
      if (result == null || !canPublish()) {
        return LibraryQueryUpdateOutcome.superseded;
      }
      _store.publishSnapshot(
        normalized,
        result,
        activity: showRefreshingStatus
            ? const LibraryQueryIdle()
            : transition.activity,
      );
      _queryTransition.finish(transition);
      return LibraryQueryUpdateOutcome.applied;
    } on Object catch (error) {
      final wasSuperseded = !canPublish();
      LibraryQuerySnapshotReader.reportFailure(
        error,
        wasSuperseded: wasSuperseded,
      );
      if (wasSuperseded) {
        return LibraryQueryUpdateOutcome.superseded;
      }
      _queryTransition.finish(transition);
      _state = transition.restore(
        _state,
        activity: showRefreshingStatus
            ? LibraryQueryFailed(
                requestedQuery: normalized,
                message: error.toString(),
              )
            : null,
      );
      return LibraryQueryUpdateOutcome.failed;
    } finally {
      if (_queryTransition.finish(transition) &&
          _store.accepts(requestGeneration)) {
        _state = _state.copyWith(isLoadingTimeline: false);
      }
    }
  }

  Future<void> loadInitialTimeline() async {
    if (_store.disposed ||
        _state.roots.isEmpty ||
        _state.timeline != null ||
        _state.isLoadingTimeline ||
        !LibraryBrowseAdmission(_state).canBrowse) {
      return;
    }
    final generation = _store.generation;
    _state = _state.copyWith(
      isLoadingTimeline: true,
      timeNavigationErrorMessage: null,
    );
    try {
      final timeline = await _store.reads.timelines.run(
        () => _catalog.loadTimeline(_state.query),
      );
      if (timeline == null || !_store.accepts(generation)) {
        return;
      }
      if (timeline.revision != _state.catalogRevision ||
          timeline.queryId != _state.queryId) {
        // Repair the stale startup snapshot through the same admission and
        // visible-position checks as an expired page cursor.
        await projection.recover(generation);
        return;
      }
      _state = _state.copyWith(timeline: timeline, isLoadingTimeline: false);
    } on Object catch (error) {
      if (_store.accepts(generation)) {
        _state = _state.copyWith(
          isLoadingTimeline: false,
          timeNavigationErrorMessage: error.toString(),
        );
      }
    }
  }
}
