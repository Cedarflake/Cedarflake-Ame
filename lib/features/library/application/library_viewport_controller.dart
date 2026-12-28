import "../domain/library_gallery_group.dart";
import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";
import "library_browse_admission.dart";
import "library_catalog_commit.dart";
import "library_catalog_publication.dart";
import "library_query_pipeline.dart";
import "library_query_projection.dart";
import "library_query_refresh.dart";
import "library_result_change.dart";
import "library_root_removal_page_reader.dart";
import "library_root_removal_projection.dart";
import "library_time_navigation_requests.dart";
import "library_time_snapshot_reader.dart";
import "library_viewport_store.dart";
import "library_visible_range.dart";
import "library_window_paging.dart";
import "ports/library_catalog.dart";

export "library_query_refresh.dart" show LibraryQueryUpdateOutcome;

/// Connects the mounted result window, navigation, paging and catalog leases.
class LibraryViewportController {
  LibraryViewportController(
    this._catalog,
    LibraryState Function() readState,
    void Function(LibraryState) publishState,
    bool Function() isHostDisposed,
    this._retainPreviewPending,
  ) : _store = LibraryViewportStore(readState, publishState, isHostDisposed);

  final LibraryCatalog _catalog;
  final LibraryViewportStore _store;
  final void Function(Iterable<String>) _retainPreviewPending;
  late final _queries = LibraryQueryPipeline(_catalog, _store, _retireWindow);
  late final _paging = LibraryWindowPaging(_catalog, _store, _recoverPage);
  late final _ranges = LibraryVisibleRange(
    _store,
    _paging,
    _timeNavigation,
    prefetchTime,
  );
  late final _rootRemovalPages = LibraryRootRemovalPageReader(_catalog);
  late final _timeSnapshots = LibraryTimeSnapshotReader(_catalog);

  late final _timeNavigation = LibraryTimeNavigationRequests(
    cannotPublish: () => _cannotPublish,
    isBlocked: () => _isTimeNavigationBlocked,
    isCompatible: _isCompatibleTimeNavigation,
    load: _loadTimeNavigation,
    runExplicit: _runExplicitTimeNavigation,
    onVisibleRangeLoading: _onVisibleRangeLoading,
    onTimeAnchorLoadingReleased: _releaseTimeNavigationLoading,
  );

  LibraryState get _state => _store.state;
  set _state(LibraryState value) => _store.emit(value);
  bool get _cannotPublish => _store.disposed;
  LibraryQueryProjections get queryProjections => _queries.projections;

  void seed(LibraryState state) => _store.seed(state);

  void dispose() {
    _store.dispose();
    _queries.dispose();
    _timeNavigation.dispose();
    _ranges.retire();
  }

  void supersedeExternalRequests() => _queries.supersedeExternalRequests();

  LibraryCatalogPublicationLease? reserveCatalogPublication() =>
      _queries.reserveCatalogPublication();

  void releaseCatalogPublication(LibraryCatalogPublicationLease lease) =>
      _queries.releaseCatalogPublication(lease);

  Future<bool> refreshCurrentQuery({LibraryCatalogCommit? change}) =>
      _queries.refreshCurrentQuery(change: change);

  Future<bool> refreshPrimaryScanCatalog({
    LibraryRootConsolidation? rootConsolidation,
  }) => _queries.projection.committed(
    change: rootConsolidation == null
        ? null
        : LibraryRootsConsolidated(rootConsolidation),
  );

  LibraryQueryIntent prepareDirectorySelection() =>
      _queries.prepareDirectorySelection();

  Future<LibraryQueryUpdateOutcome> selectCoveredFolder(
    LibraryScanAlreadyCovered folder,
    LibraryQueryIntent intent,
  ) => _queries.selectCoveredFolder(folder, intent);

  Future<bool> updateQuery(
    LibraryGalleryQuery query, {
    String? anchorLocationId,
    String? anchorAssetId,
    LibraryGalleryGroupKey? anchorGroupKey,
    int? fallbackGlobalItemIndex,
    bool forceRefresh = false,
    bool showRefreshingStatus = true,
  }) => _queries.update(
    query,
    anchor: anchorLocationId == null
        ? null
        : LibraryQueryAnchor(
            requestedLocationId: anchorLocationId,
            assetId: anchorAssetId,
            groupKey: anchorGroupKey,
            fallbackGlobalItemIndex: fallbackGlobalItemIndex ?? 0,
          ),
    forceRefresh: forceRefresh,
    showRefreshingStatus: showRefreshingStatus,
  );

  Future<LibraryQueryUpdateOutcome> refreshFromSynchronization({
    required BigInt catalogRevision,
  }) => _queries.projection.follow(LibraryCatalogChanged(catalogRevision));

  Future<LibraryQueryUpdateOutcome> followResults(
    LibraryResultChange change, {
    required bool Function() stillWanted,
  }) => _queries.projection.follow(change, stillWanted: stillWanted);

  Future<void> loadInitialTimeline() => _queries.loadInitialTimeline();
  Future<void> loadNextPage() => _paging.loadNextPage();
  Future<bool> loadPreviousPage() => _paging.loadPreviousPage();

  void ensureVisibleRange({
    required int startItemOffset,
    required int endItemOffsetExclusive,
  }) {
    if (_queries.replacing) return;
    _ranges.ensureVisibleRange(
      startItemOffset: startItemOffset,
      endItemOffsetExclusive: endItemOffsetExclusive,
    );
  }

  Future<bool> jumpToTime(LibraryTimeBucket bucket, {int itemOffset = 0}) =>
      _requestTimeNavigation(
        bucket,
        itemOffset: itemOffset,
        ownsVisibleRange: true,
      );

  Future<bool> _runExplicitTimeNavigation(Future<bool> navigation) async {
    if (_state.timeRead == LibraryTimeRead.prefetch) {
      _state = _state.copyWith(timeRead: LibraryTimeRead.seek);
    }
    final outcome = await _queries.coordinator.runUser(() async {
      final didNavigate = await navigation;
      return didNavigate
          ? LibraryQueryUpdateOutcome.applied
          : LibraryQueryUpdateOutcome.superseded;
    });
    return outcome == LibraryQueryUpdateOutcome.applied;
  }

  Future<bool> prefetchTime(LibraryTimeBucket bucket, {int itemOffset = 0}) {
    return _requestTimeNavigation(
      bucket,
      itemOffset: itemOffset,
      ownsVisibleRange: false,
    );
  }

  Future<bool> _requestTimeNavigation(
    LibraryTimeBucket bucket, {
    required int itemOffset,
    required bool ownsVisibleRange,
  }) {
    final timeline = _state.timeline;
    if (timeline == null || _queries.replacing) {
      return Future.value(false);
    }
    if (ownsVisibleRange) {
      _ranges.clearPending();
    }
    final anchor = LibraryTimeAnchor(
      revision: timeline.revision,
      queryId: timeline.queryId,
      monthKey: bucket.monthKey,
      itemOffset: itemOffset.clamp(
        0,
        bucket.itemCount > 0 ? bucket.itemCount - 1 : 0,
      ),
    );
    final globalItemOffset = _globalItemOffsetForAnchor(
      timeline,
      bucket,
      anchor.itemOffset,
    );
    final loadedStart = _state.windowStartItemOffset;
    final loadedEnd = loadedStart + _state.assets.length;
    final needsVisibleRangeLoading =
        ownsVisibleRange &&
        (globalItemOffset < loadedStart || globalItemOffset >= loadedEnd);
    return _timeNavigation.request(
      query: _state.query,
      timeline: timeline,
      anchor: anchor,
      globalItemOffset: globalItemOffset,
      ownsVisibleRange: ownsVisibleRange,
      needsVisibleRangeLoading: needsVisibleRangeLoading,
    );
  }

  void _onVisibleRangeLoading(bool loading) => _ranges.setLoading(loading);

  Future<bool> _recoverPage(int generation) {
    // A pending date selection waits for this page to settle and resolves
    // its own stale anchor. Joining that selection here would block both.
    if (_timeNavigation.hasPendingSeek) return Future.value(false);
    return _queries.projection.recover(generation);
  }

  bool get _isTimeNavigationBlocked =>
      !LibraryBrowseAdmission(_state).canNavigateTime ||
      (_queries.coordinator.defersPrefetch && !_timeNavigation.hasPendingSeek);

  bool _isCompatibleTimeNavigation(LibraryTimeNavigationRequest request) {
    final timeline = _state.timeline;
    return timeline != null &&
        timeline.revision == request.currentTimeline.revision &&
        timeline.queryId == request.currentTimeline.queryId &&
        _state.query == request.query;
  }

  Future<bool> _loadTimeNavigation(LibraryTimeNavigationRequest request) async {
    if (!_timeNavigation.ownsExplicitIntent(request) &&
        request.currentItemOffset >= _state.windowStartItemOffset &&
        request.currentItemOffset <
            _state.windowStartItemOffset + _state.assets.length) {
      return true;
    }
    final hadQueryTransition = _queries.retireTransition();
    final generation = _store.replaceWindow();
    _timeNavigation.beginLoading(request);
    _state = _state.copyWith(
      timeRead: _timeNavigation.ownsExplicitIntent(request)
          ? LibraryTimeRead.seek
          : LibraryTimeRead.prefetch,
      isLoadingTimeline: hadQueryTransition ? false : _state.isLoadingTimeline,
      timeNavigationErrorMessage: null,
    );
    try {
      final result = await _timeSnapshots.load(
        request,
        canPublish: () => _canPublishTimeNavigation(request, generation),
        ownsExplicitIntent: () => _timeNavigation.ownsExplicitIntent(request),
        recoverPassive: () async {
          await _queries.projection.recover(
            generation,
            stillWanted: () =>
                _timeNavigation.accepts(request) &&
                !_timeNavigation.ownsExplicitIntent(request),
          );
        },
      );
      if (result == null || !_canPublishTimeNavigation(request, generation)) {
        return false;
      }
      final snapshot = result.snapshot;
      _retainPreviewPending(snapshot.assets.map((asset) => asset.locationId));
      _timeNavigation.adoptResolution(request, result);
      _store.publishTime(result);
      return true;
    } on LibraryCatalogFailure catch (error) {
      if (!_canPublishTimeNavigation(request, generation)) {
        return false;
      }
      _state = _state.copyWith(
        timeRead: LibraryTimeRead.none,
        timeNavigationErrorMessage: error.toString(),
      );
      return false;
    } on Object catch (error) {
      if (_canPublishTimeNavigation(request, generation)) {
        _state = _state.copyWith(
          timeRead: LibraryTimeRead.none,
          timeNavigationErrorMessage: error.toString(),
        );
      }
      return false;
    } finally {
      _timeNavigation.releaseLoading(request);
    }
  }

  bool _canPublishTimeNavigation(
    LibraryTimeNavigationRequest request,
    int generation,
  ) {
    return _store.accepts(generation) && _timeNavigation.accepts(request);
  }

  void _releaseTimeNavigationLoading() {
    if (!_cannotPublish && _state.isLoadingTimeAnchor) {
      _state = _state.copyWith(timeRead: LibraryTimeRead.none);
    }
  }

  void cancelTimeNavigation() {
    if (_cannotPublish) {
      return;
    }
    if (!_timeNavigation.cancel()) {
      if (_state.activeTimeAnchor != null) {
        _state = _state.copyWith(activeTimeAnchor: null);
      }
      return;
    }
    if (_state.isLoadingTimeAnchor || _state.activeTimeAnchor != null) {
      _state = _state.copyWith(
        activeTimeAnchor: null,
        timeRead: LibraryTimeRead.none,
      );
    }
    _ranges.setLoading(false);
  }

  void publishCommittedRootRemovalProjection(LibraryRoot removedRoot) {
    final projection = projectCommittedRootRemoval(_state, removedRoot);
    _retainPreviewPending(projection.assets.map((asset) => asset.locationId));
    _store.reset(projection);
  }

  Future<bool> reloadCommittedRootRemovalFirstPage({
    required String removedRootId,
    LibraryQueryAnchor? anchor,
  }) async {
    final generation = _store.generation;
    final projectionRead = queryProjections.beginRead();
    final query = _state.query;
    final result = await _rootRemovalPages.loadCurrent(
      removedRootId: removedRootId,
      query: query,
      anchor: anchor,
      canPublish: () =>
          _store.accepts(generation) &&
          queryProjections.accepts(projectionRead),
    );
    if (result == null ||
        !_store.accepts(generation) ||
        !queryProjections.accepts(projectionRead)) {
      return false;
    }
    _store.publishSnapshot(query, result);
    return true;
  }

  void _retireWindow() {
    _ranges.retire();
    _timeNavigation.supersedeQuery();

    if (!_cannotPublish &&
        (_state.isLoadingPage ||
            _state.isLoadingPreviousPage ||
            _state.isLoadingTimeAnchor ||
            _state.isLoadingVisibleRange)) {
      _state = _state.copyWith(
        isLoadingPage: false,
        isLoadingPreviousPage: false,
        timeRead: LibraryTimeRead.none,
        isLoadingVisibleRange: false,
      );
    }
  }

  static int _globalItemOffsetForAnchor(
    LibraryTimeline timeline,
    LibraryTimeBucket selectedBucket,
    int itemOffset,
  ) {
    var precedingItems = 0;
    for (final bucket in timeline.buckets) {
      if (identical(bucket, selectedBucket) ||
          bucket.monthKey == selectedBucket.monthKey) {
        return (precedingItems + itemOffset)
            .clamp(0, timeline.totalItems)
            .toInt();
      }
      precedingItems += bucket.itemCount;
    }
    return 0;
  }
}
