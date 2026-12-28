import "dart:async";

import "package:flutter/widgets.dart";

import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../application/library_controller.dart";
import "../../application/library_query_projection.dart";
import "../../domain/gallery_layout_manifest.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../../domain/library_view_preferences.dart";
import "../widgets/library_gallery_layout.dart";
import "../widgets/library_virtual_gallery_geometry.dart";
import "library_filmstrip_position.dart";
import "library_gallery_dimension_publication.dart";
import "library_gallery_layout_continuity.dart";
import "library_gallery_layout_feedback.dart";
import "library_gallery_position.dart";
import "library_gallery_query_transition.dart";
import "library_gallery_reflow.dart";
import "library_viewer_session.dart";
import "library_workspace_result_handoff.dart";

/// Owns the mounted gallery's single scroll attachment and position transitions.
/// Application publications keep their own generation and catalog authority.
class LibraryGalleryGeometry extends ChangeNotifier {
  LibraryGalleryGeometry({
    required this.controller,
    required this.readState,
    required this.viewer,
    required LibraryFilmstripPosition filmstrip,
    required LibraryViewPreferences preferences,
  }) : _layoutShape = preferences.layoutShape,
       _thumbnailSize = preferences.thumbnailSize {
    scrollController = AmeScrollController(
      onAttach: _handleGalleryScrollPositionAttached,
      onDetach: _handleGalleryScrollPositionDetached,
    );
    feedback = LibraryGalleryLayoutFeedback(
      scrollController: scrollController,
      readState: readState,
      readPrevious: controller.loadPreviousPage,
    );
    dimensions = LibraryGalleryDimensionPublication(
      readState: readState,
      capturePosition: capture,
      hasPendingTransition: () =>
          _transition != null || queryTransition.pendingPosition != null,
      onUserScrollingChanged: scrollActivityChanged,
      onPublished: _handleRecoveredDimensionPublication,
    );
    _dimensionSubscription = controller.watchLayoutDimensionUpdates().listen(
      dimensions.accept,
    );
    queryTransition = LibraryGalleryQueryTransition(
      readState: readState,
      capturePosition: (allowPreviousQueryIdentity) => capture(
        readState(),
        allowPreviousQueryIdentity: allowPreviousQueryIdentity,
      ),
      readViewerAnchor: _readViewerQueryAnchor,
      readViewerBrowseAnchor: filmstrip.read,
      reconcileViewer: viewer.reconcile,
      onPublished: handoff.publish,
      onFailed: dimensions.schedulePublication,
    );
    _queryProjection = controller.queryProjections.attach(queryTransition);
  }

  final LibraryController controller;
  final LibraryState Function() readState;
  final LibraryViewerSession viewer;
  late final AmeScrollController scrollController;
  final Set<ScrollPosition> _positions = {};
  final positionResolver = LibraryGalleryPositionResolver();
  final _continuity = LibraryGalleryLayoutContinuity();
  late final LibraryGalleryLayoutFeedback feedback;
  late final LibraryGalleryDimensionPublication dimensions;
  late final StreamSubscription<LibraryGalleryLayoutDimensionUpdate>
  _dimensionSubscription;
  late final LibraryGalleryQueryTransition queryTransition;
  late final LibraryQueryProjectionRegistration _queryProjection;
  late final handoff = LibraryWorkspaceResultHandoff(
    onPublished: _publishQueryPosition,
  );

  LibraryGalleryVisiblePosition? _visible;
  LibraryGalleryLayoutTransition? _transition;
  int _generation = 0;
  GalleryLayoutShape _layoutShape;
  GalleryThumbnailSize _thumbnailSize;
  bool _disposed = false;

  LibraryGalleryLayoutTransition? get transition => _transition;
  GalleryLayoutShape get layoutShape => _layoutShape;
  GalleryThumbnailSize get thumbnailSize => _thumbnailSize;

  void visiblePositionChanged(LibraryGalleryVisiblePosition position) {
    if (!_disposed &&
        _transition == null &&
        queryTransition.pendingPosition == null) {
      _visible = position;
    }
  }

  void layoutChanged(
    LibraryGalleryLayoutMetrics metrics,
    LibraryVirtualGalleryGeometry geometry,
  ) {
    feedback.accept(
      metrics,
      geometry,
      transitioning: _transition != null,
      anchorItemIndex: _visible?.globalItemIndex,
    );
  }

  void scrollActivityChanged(bool isScrolling) {
    if (_disposed) return;
    queryTransition.setUserScrolling(isScrolling);
    if (isScrolling) {
      _transition?.interrupt();
      controller.queryProjections.invalidatePosition();
    }
  }

  void _handleGalleryScrollPositionAttached(ScrollPosition position) {
    _positions.add(position);
    position.isScrollingNotifier.addListener(_synchronizeGalleryScrollActivity);
    _synchronizeGalleryScrollActivity();
  }

  void _handleGalleryScrollPositionDetached(ScrollPosition position) {
    _continuity.clear();
    position.isScrollingNotifier.removeListener(
      _synchronizeGalleryScrollActivity,
    );
    _positions.remove(position);
    _synchronizeGalleryScrollActivity();
  }

  void _synchronizeGalleryScrollActivity() {
    if (!_disposed) {
      dimensions.setUserScrolling(scrollController.isUserScrolling);
    }
  }

  void _handleRecoveredDimensionPublication(
    LibraryGalleryVisiblePosition? anchor,
  ) {
    if (_disposed) {
      return;
    }
    _continuity.clear();
    if (_layoutShape == GalleryLayoutShape.equalHeight && anchor != null) {
      _generation += 1;
      _transition = LibraryGalleryLayoutTransition(
        generation: _generation,
        position: anchor,
        scrollPosition: _attached,
      );
    }
    notifyListeners();
  }

  LibraryAsset? _readViewerQueryAnchor() {
    final assetId = viewer.assetId;
    if (assetId == null) return null;
    final locationId = viewer.locationId;
    for (final asset in readState().assets) {
      if (asset.assetId == assetId &&
          (locationId == null || asset.locationId == locationId)) {
        return asset;
      }
    }
    return viewer.retainedAsset;
  }

  void _publishQueryPosition(LibraryGalleryQueryPublication publication) {
    if (_disposed || !queryTransition.isCurrent(publication.generation)) {
      return;
    }
    _continuity.clear();
    final nextPosition = publication.position;
    if (!publication.preservePosition) {
      _resetGalleryScrollPositions();
    }
    feedback.reset();
    _visible = nextPosition;
    if (nextPosition == null) {
      _transition = null;
    } else {
      _generation += 1;
      _transition = publication.preservePosition
          ? LibraryGalleryLayoutTransition(
              generation: _generation,
              position: nextPosition,
              scrollPosition: _attached,
              scrollEdge: nextPosition.scrollEdge,
            )
          : LibraryGalleryLayoutTransition.start(
              generation: _generation,
              position: nextPosition,
            );
    }
    notifyListeners();
    if (!publication.preservePosition) {
      _scheduleGalleryStartReset(publication.generation);
    }
  }

  void _scheduleGalleryStartReset(int requestGeneration) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !queryTransition.isCurrent(requestGeneration)) {
        return;
      }
      _resetGalleryScrollPositions();
    });
  }

  void _resetGalleryScrollPositions() {
    for (final position in _positions) {
      if ((position.pixels - position.minScrollExtent).abs() >= 0.5) {
        position.jumpTo(position.minScrollExtent);
      }
    }
  }

  bool changeLayout({GalleryLayoutShape? shape, GalleryThumbnailSize? size}) {
    if ((shape == null || shape == _layoutShape) &&
        (size == null || size == _thumbnailSize)) {
      return false;
    }
    feedback.retirePrepend();
    final state = readState();
    final position = capture(state);
    dimensions.resetVisibleRange();
    if (position != null) {
      _generation += 1;
      _transition = _continuity.begin(
        generation: _generation,
        current: position,
        scrollPosition: _attached,
      );
    } else {
      _continuity.clear();
      _transition = null;
    }
    _layoutShape = shape ?? _layoutShape;
    _thumbnailSize = size ?? _thumbnailSize;
    notifyListeners();
    return true;
  }

  LibraryGalleryVisiblePosition? capture(
    LibraryState state, {
    bool allowPreviousQueryIdentity = false,
  }) {
    bool matchesCurrentIdentity(LibraryGalleryVisiblePosition position) {
      return position.queryId == state.queryId &&
          position.revision == state.catalogRevision;
    }

    final transition = _transition;
    final transitionPosition = transition?.position;
    if (transition != null &&
        transitionPosition != null &&
        transition.retainsScrollPosition(_attached) &&
        (matchesCurrentIdentity(transitionPosition) ||
            allowPreviousQueryIdentity)) {
      return _positionWithAssetIdentity(transitionPosition, state);
    }
    final pendingPosition = queryTransition.pendingPosition;
    if (pendingPosition != null &&
        (matchesCurrentIdentity(pendingPosition) ||
            allowPreviousQueryIdentity)) {
      return _positionWithAssetIdentity(pendingPosition, state);
    }
    final resolvedPosition = _resolve(state);
    if (resolvedPosition != null && matchesCurrentIdentity(resolvedPosition)) {
      return _positionWithAssetIdentity(resolvedPosition, state);
    }
    final visiblePosition = _visible;
    return visiblePosition != null && matchesCurrentIdentity(visiblePosition)
        ? _positionWithAssetIdentity(visiblePosition, state)
        : null;
  }

  LibraryGalleryVisiblePosition? _resolve(LibraryState state) {
    if (scrollController.hasClients) {
      final scrollPosition = scrollController.position;
      return positionResolver
          .resolve(
            queryId: state.queryId,
            revision: state.catalogRevision,
            scrollOffset: scrollPosition.pixels,
            viewportDimension: scrollPosition.viewportDimension,
            manifest: state.layoutManifest,
          )
          ?.withScrollEdge(LibraryGalleryScrollEdge.capture(scrollPosition));
    }
    return null;
  }

  ScrollPosition? get _attached =>
      scrollController.hasClients ? scrollController.position : null;

  LibraryGalleryVisiblePosition _positionWithAssetIdentity(
    LibraryGalleryVisiblePosition position,
    LibraryState state,
  ) {
    if (position.assetId != null) {
      return position;
    }
    final asset = _assetByLocation(state.assets, position.locationId);
    if (asset == null) {
      return position;
    }
    return LibraryGalleryVisiblePosition(
      queryId: position.queryId,
      revision: position.revision,
      monthKey: position.monthKey,
      locationId: position.locationId,
      entryId: position.entryId,
      assetId: asset.assetId,
      globalItemIndex: position.globalItemIndex,
      itemFraction: position.itemFraction,
      viewportFraction: position.viewportFraction,
      scrollEdge: position.scrollEdge,
    );
  }

  void completeTransition(int generation) {
    final transition = _transition;
    if (_disposed || transition?.generation != generation) {
      return;
    }
    _continuity.complete(generation);
    _visible = _resolve(readState()) ?? transition?.position;
    _transition = null;
    notifyListeners();
    dimensions.schedulePublication();
  }

  void beginTimelineNavigation() {
    queryTransition.beginNavigation();
    controller.queryProjections.invalidatePosition();
    _continuity.clear();
    _transition = null;
    feedback.retirePrepend();
    dimensions.beginNavigation();
    notifyListeners();
  }

  LibraryGalleryVisiblePosition? initialPosition(LibraryState state) {
    final revision = state.catalogRevision;
    if (revision == null || state.assets.isEmpty) {
      return null;
    }
    final visiblePosition = _visible;
    final manifest = state.layoutManifest;
    if (visiblePosition != null && manifest != null) {
      final rebased = rebaseLibraryGalleryPosition(visiblePosition, manifest);
      if (rebased != null) return rebased;
    }
    final loadedEnd = state.windowStartItemOffset + state.assets.length;
    if (visiblePosition != null &&
        visiblePosition.queryId == state.queryId &&
        visiblePosition.revision == revision &&
        visiblePosition.globalItemIndex >= state.windowStartItemOffset &&
        visiblePosition.globalItemIndex < loadedEnd) {
      return _positionWithAssetIdentity(visiblePosition, state);
    }
    return LibraryGalleryVisiblePosition(
      queryId: state.queryId,
      revision: revision,
      monthKey: state.timeline?.buckets.firstOrNull?.monthKey,
      locationId: state.assets.first.locationId,
      entryId: state.assets.first.galleryEntryId,
      assetId: state.assets.first.assetId,
      globalItemIndex: state.windowStartItemOffset,
      itemFraction: 0,
      viewportFraction: 0,
      scrollEdge: state.windowStartItemOffset == 0
          ? LibraryGalleryScrollEdge.start
          : null,
    );
  }

  static LibraryAsset? _assetByLocation(
    List<LibraryAsset> assets,
    String locationId,
  ) {
    for (final asset in assets) {
      if (asset.locationId == locationId) {
        return asset;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _continuity.clear();
    controller.queryProjections.detach(_queryProjection);
    queryTransition.dispose();
    handoff.dispose();
    dimensions.dispose();
    unawaited(_dimensionSubscription.cancel());
    for (final position in _positions) {
      position.isScrollingNotifier.removeListener(
        _synchronizeGalleryScrollActivity,
      );
    }
    _positions.clear();
    scrollController.dispose();
    feedback.dispose();
    super.dispose();
  }
}
