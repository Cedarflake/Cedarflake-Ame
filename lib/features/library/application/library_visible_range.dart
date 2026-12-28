import "dart:async";

import "../domain/library_models.dart";
import "../domain/library_state.dart";
import "library_time_navigation_requests.dart";
import "library_viewport_store.dart";
import "library_window_paging.dart";

const _maxVisibleRangePageLoads = 2;
typedef _VisibleRangeRequest = ({
  int generation,
  String queryId,
  BigInt? revision,
  int start,
  int end,
});

enum _RangeRead { previous, next, time }

/// Tracks the latest visible window independently of foreground query intent.
class LibraryVisibleRange {
  LibraryVisibleRange(
    this._store,
    this._paging,
    this._timeNavigation,
    this._prefetch,
  );
  final LibraryViewportStore _store;
  final LibraryWindowPaging _paging;
  final LibraryTimeNavigationRequests _timeNavigation;
  final Future<bool> Function(LibraryTimeBucket, {required int itemOffset})
  _prefetch;

  int _queryGeneration = 0;
  _VisibleRangeRequest? _pendingVisibleRange;
  _VisibleRangeRequest? _activeVisibleRange;
  _VisibleRangeRequest? _failedPrefetch;
  int? _drainingGeneration;
  bool get _cannotPublish => _store.disposed;
  LibraryState get _state => _store.state;
  void clearPending() => _pendingVisibleRange = null;

  void retire() {
    _queryGeneration++;
    _pendingVisibleRange = null;
    _activeVisibleRange = null;
    _failedPrefetch = null;
  }

  void ensureVisibleRange({
    required int startItemOffset,
    required int endItemOffsetExclusive,
  }) {
    if (_cannotPublish || endItemOffsetExclusive <= startItemOffset) {
      return;
    }
    final totalItems = _state.timeline?.totalItems ?? 0;
    if (totalItems <= 0) {
      return;
    }
    final start = startItemOffset.clamp(0, totalItems - 1).toInt();
    final end = endItemOffsetExclusive.clamp(start + 1, totalItems).toInt();
    final request = (
      generation: _queryGeneration,
      queryId: _state.queryId,
      revision: _state.catalogRevision,
      start: start,
      end: end,
    );
    if (!_ownsVisibleRangeRequest(request) ||
        !_timeNavigation.retainsVisibleRange(
          start: request.start,
          end: request.end,
        )) {
      return;
    }
    if (!_timeNavigation.hasVisibleRangeOwner) {
      _timeNavigation.retainPassiveInRange(
        start: request.start,
        end: request.end,
      );
    }
    if (_failedPrefetch != request) _failedPrefetch = null;
    final read = _nextRead(request);
    if (read == null) {
      clearPending();
      setLoading(false);
      return;
    }
    if (_pendingVisibleRange == request) return;
    if (_activeVisibleRange == request && read != _RangeRead.time) {
      clearPending();
      return;
    }
    _pendingVisibleRange = request;
    setLoading(true);
    _scheduleVisibleRangeDrain();
  }

  // Layout changes may report an edge repeatedly, including after a failed
  // page read. Only explicit retry should reissue that cursor.
  _RangeRead? _nextRead(_VisibleRangeRequest request) {
    final state = _state;
    if (state.assets.isEmpty) return null;
    final start = state.windowStartItemOffset;
    final end = start + state.assets.length;
    if (request.end <= start || request.start >= end) {
      if (request == _failedPrefetch &&
          state.timeNavigationErrorMessage != null) {
        return null;
      }
      return state.timeline?.buckets.isNotEmpty == true
          ? _RangeRead.time
          : null;
    }
    if (request.start < start &&
        state.previousCursor != null &&
        state.previousPageErrorMessage == null) {
      return _RangeRead.previous;
    }
    if (request.end > end &&
        state.nextCursor != null &&
        state.pageErrorMessage == null) {
      return _RangeRead.next;
    }
    return null;
  }

  bool _ownsVisibleRangeRequest(_VisibleRangeRequest request) {
    return !_cannotPublish &&
        request.generation == _queryGeneration &&
        request.queryId == _state.queryId &&
        request.revision == _state.catalogRevision;
  }

  void _scheduleVisibleRangeDrain() {
    if (_cannotPublish ||
        _drainingGeneration == _queryGeneration ||
        _pendingVisibleRange == null) {
      return;
    }
    final generation = _queryGeneration;
    _drainingGeneration = generation;
    unawaited(Future<void>.microtask(() => _drainVisibleRange(generation)));
  }

  Future<void> _drainVisibleRange(int generation) async {
    try {
      while (!_cannotPublish && generation == _queryGeneration) {
        final request = _pendingVisibleRange;
        _pendingVisibleRange = null;
        if (request == null) {
          return;
        }
        if (!_ownsVisibleRangeRequest(request)) {
          continue;
        }
        _activeVisibleRange = request;
        try {
          await _loadVisibleRange(request);
        } finally {
          if (_activeVisibleRange == request) {
            _activeVisibleRange = null;
          }
        }
      }
    } finally {
      if (_drainingGeneration == generation) {
        _drainingGeneration = null;
        setLoading(false);
      }
    }
  }

  void setLoading(bool isLoading) {
    final shouldShowLoading =
        isLoading ||
        _pendingVisibleRange != null ||
        _activeVisibleRange != null ||
        _timeNavigation.hasVisibleRangeLoading;
    if (_cannotPublish || _state.isLoadingVisibleRange == shouldShowLoading) {
      return;
    }
    _store.emit(_state.copyWith(isLoadingVisibleRange: shouldShowLoading));
  }

  Future<void> _loadVisibleRange(_VisibleRangeRequest request) async {
    for (var attempt = 0; attempt < _maxVisibleRangePageLoads; attempt++) {
      if (_cannotPublish ||
          _pendingVisibleRange != null ||
          !_ownsVisibleRangeRequest(request) ||
          !_timeNavigation.retainsVisibleRange(
            start: request.start,
            end: request.end,
          )) {
        return;
      }
      final start = _state.windowStartItemOffset;
      switch (_nextRead(request)) {
        case null:
          return;
        case _RangeRead.time:
          await _loadDisjointVisibleRange(request);
          if (_ownsVisibleRangeRequest(request) &&
              _state.timeNavigationErrorMessage != null) {
            _failedPrefetch = request;
          }
          return;
        case _RangeRead.previous:
          final loaded = await _paging.loadPreviousPage();
          if (!loaded ||
              !_ownsVisibleRangeRequest(request) ||
              _state.windowStartItemOffset >= start) {
            return;
          }
        case _RangeRead.next:
          final end = start + _state.assets.length;
          await _paging.loadNextPage();
          if (!_ownsVisibleRangeRequest(request) ||
              _state.windowStartItemOffset + _state.assets.length <= end) {
            return;
          }
      }
    }
  }

  Future<void> _loadDisjointVisibleRange(_VisibleRangeRequest request) async {
    if (!_ownsVisibleRangeRequest(request)) {
      return;
    }
    final timeline = _state.timeline;
    if (timeline == null || timeline.buckets.isEmpty) {
      return;
    }
    final target = request.start
        .clamp(0, timeline.totalItems > 0 ? timeline.totalItems - 1 : 0)
        .toInt();
    var precedingItems = 0;
    for (final bucket in timeline.buckets) {
      final bucketEnd = precedingItems + bucket.itemCount;
      if (target < bucketEnd) {
        await _prefetch(bucket, itemOffset: target - precedingItems);
        return;
      }
      precedingItems = bucketEnd;
    }
    final lastBucket = timeline.buckets.last;
    await _prefetch(
      lastBucket,
      itemOffset: lastBucket.itemCount > 0 ? lastBucket.itemCount - 1 : 0,
    );
  }
}
