import "package:material_ui/material_ui.dart";
import "package:flutter/scheduler.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_controller.dart";
import "../../domain/gallery_layout_manifest.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../coordination/gallery_selection.dart";
import "../coordination/library_gallery_motion_publication.dart";
import "../gallery_view_options.dart";
import "library_cover_preview_size.dart";
import "library_exact_extent_sliver.dart";
import "library_gallery_interaction.dart";
import "../coordination/library_gallery_viewport_feedback.dart";
import "library_gallery_layout.dart";
import "library_gallery_card_metrics.dart";
import "library_gallery_grouping.dart";
import "library_gallery_layout_snapshot.dart";
import "library_gallery_layout_motion.dart";
import "library_gallery_motion_entries.dart";
import "../coordination/library_gallery_position.dart";
import "../coordination/library_gallery_reflow.dart";
import "library_photo_tile.dart";
import "library_virtual_gallery_geometry.dart";
import "library_workbench_metrics.dart";

export "../coordination/library_gallery_position.dart";
export "../coordination/library_gallery_viewport_feedback.dart"
    show LibraryGalleryVisibleRange;

class _LibraryGalleryScrollViewKey extends GlobalObjectKey {
  const _LibraryGalleryScrollViewKey(super.value);

  @override
  String toString() => "[<'library-photo-wall'>]";
}

class _LibraryGalleryInteractionKey extends GlobalObjectKey {
  const _LibraryGalleryInteractionKey(super.value);
}

class _LibraryGalleryMotionKey extends GlobalObjectKey {
  const _LibraryGalleryMotionKey(super.value);
}

class LibraryGalleryWall extends StatelessWidget {
  const LibraryGalleryWall({
    required this.state,
    required this.controller,
    required this.scrollController,
    required this.layoutShape,
    required this.thumbnailSize,
    required this.selection,
    required this.isSelecting,
    this.isSidebarResizing = false,
    required this.onOpen,
    required this.onToggleSelection,
    required this.onViewInformation,
    required this.onCopyPath,
    required this.onRevealFile,
    this.onFindRelated,
    required this.onVisiblePositionChanged,
    this.onVisibleRangeChanged,
    required this.onLoadPrevious,
    required this.onLayoutChanged,
    this.layoutManifest,
    this.initialQueryWidePosition,
    this.layoutTransition,
    this.onLayoutTransitionApplied,
    this.positionResolver,
    super.key,
  });

  final LibraryState state;
  final LibraryController controller;
  final ScrollController scrollController;
  final GalleryLayoutShape layoutShape;
  final GalleryThumbnailSize thumbnailSize;
  final GallerySelection selection;
  final bool isSelecting;
  final bool isSidebarResizing;
  final ValueChanged<LibraryAsset> onOpen;
  final ValueChanged<LibraryAsset> onToggleSelection;
  final ValueChanged<LibraryAsset> onViewInformation;
  final ValueChanged<LibraryAsset> onCopyPath;
  final ValueChanged<LibraryAsset> onRevealFile;
  final ValueChanged<LibraryAsset>? onFindRelated;
  final ValueChanged<LibraryGalleryVisiblePosition> onVisiblePositionChanged;
  final ValueChanged<LibraryGalleryVisibleRange>? onVisibleRangeChanged;
  final Future<void> Function() onLoadPrevious;
  final LibraryGalleryLayoutManifest? layoutManifest;
  final LibraryGalleryVisiblePosition? initialQueryWidePosition;
  final LibraryGalleryLayoutTransition? layoutTransition;
  final ValueChanged<int>? onLayoutTransitionApplied;
  final LibraryGalleryPositionResolver? positionResolver;
  final void Function(
    LibraryGalleryLayoutMetrics metrics,
    LibraryVirtualGalleryGeometry virtualGeometry,
  )
  onLayoutChanged;

  static const double _maximumViewportExtent = 16384;
  static const _leadingHorizontalPadding =
      LibraryWorkbenchMetrics.photoWallInset;
  static const double _trailingHorizontalPadding = 16;

  static bool _hasUsableViewport(BoxConstraints constraints) {
    return constraints.maxWidth.isFinite &&
        constraints.maxHeight.isFinite &&
        constraints.maxWidth > 0 &&
        constraints.maxHeight > 0 &&
        constraints.maxWidth <= _maximumViewportExtent &&
        constraints.maxHeight <= _maximumViewportExtent;
  }

  static bool _hasUsableAvailableWidth(double value) {
    return value.isFinite && value > 0 && value <= _maximumViewportExtent;
  }

  @override
  Widget build(BuildContext context) {
    final isActive = TickerMode.valuesOf(context).enabled;
    final manifest = layoutManifest;
    if (manifest != null &&
        manifest.queryId == state.queryId &&
        manifest.revision == state.catalogRevision &&
        manifest.itemCount ==
            (state.timeline?.totalItems ?? state.assets.length)) {
      return _ManifestLibraryGalleryWall(
        state: state,
        controller: controller,
        scrollController: scrollController,
        thumbnailSize: thumbnailSize,
        layoutShape: layoutShape,
        selection: selection,
        isSelecting: isSelecting,
        isSidebarResizing: isSidebarResizing,
        manifest: manifest,
        onOpen: onOpen,
        onToggleSelection: onToggleSelection,
        onViewInformation: onViewInformation,
        onCopyPath: onCopyPath,
        onRevealFile: onRevealFile,
        onFindRelated: onFindRelated,
        onVisiblePositionChanged: onVisiblePositionChanged,
        onVisibleRangeChanged: onVisibleRangeChanged,
        onLoadPrevious: onLoadPrevious,
        onLayoutChanged: onLayoutChanged,
        initialQueryWidePosition: initialQueryWidePosition,
        layoutTransition: layoutTransition,
        onLayoutTransitionApplied: onLayoutTransitionApplied,
        positionResolver: positionResolver,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!_hasUsableViewport(constraints)) {
          return const SizedBox.shrink();
        }
        const horizontalPadding = _leadingHorizontalPadding;
        final availableWidth =
            constraints.maxWidth -
            _leadingHorizontalPadding -
            _trailingHorizontalPadding;
        if (!_hasUsableAvailableWidth(availableWidth)) {
          return const SizedBox.shrink();
        }
        final entries = LibraryGalleryLayoutEntry.build(
          context.l10n,
          minimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
          assets: state.assets,
          availableWidth: availableWidth,
          layoutShape: layoutShape,
          thumbnailSize: thumbnailSize,
          sortKey: state.query.sortKey,
          grouping: LibraryGalleryGrouping.forQuery(state.query),
        );
        final layoutMetrics = LibraryGalleryLayoutMetrics.fromEntries(
          context.l10n,
          entries,
          topPadding: 18,
          bottomPadding: 72,
          itemIndexBase: state.windowStartItemOffset,
        );
        final entryStartOffsets = _entryStartOffsets(entries);
        final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
        final previewEdgesByLocation = <String, int>{
          for (final entry in entries)
            for (final cell in entry.cells)
              cell.asset.locationId: libraryCoverPreviewSize(
                imageWidth: cell.asset.width,
                imageHeight: cell.asset.height,
                width: cell.width,
                height: entry.rowHeight,
                devicePixelRatio: devicePixelRatio,
              ).previewEdge,
        };
        final virtualGeometry = LibraryVirtualGalleryGeometry.calculate(
          timeline: state.timeline,
          availableWidth: availableWidth,
          viewportExtent: constraints.maxHeight,
          layoutShape: layoutShape,
          thumbnailSize: thumbnailSize,
          sortKey: state.query.sortKey,
          grouping: LibraryGalleryGrouping.forQuery(state.query),
          loadedContentExtent: layoutMetrics.contentExtent,
          windowStartItemOffset: state.windowStartItemOffset,
          loadedItemCount: state.assets.length,
          queryId: state.queryId,
        );
        final layoutCorrection = _layoutCorrectionForTransition(
          transition: layoutTransition,
          state: state,
          entries: entries,
          metrics: layoutMetrics,
          virtualGeometry: virtualGeometry,
          viewportExtent: constraints.maxHeight,
          scrollController: scrollController,
          positionResolver: positionResolver,
          fallbackPosition: initialQueryWidePosition,
        );
        positionResolver?.update(
          queryId: state.queryId,
          revision: state.catalogRevision,
          resolve: (scrollOffset, viewportDimension) => _positionAtOffset(
            entries,
            entryStartOffsets,
            scrollOffset - virtualGeometry.leadingExtent,
            viewportDimension,
            state.windowStartItemOffset,
            state.queryId,
            state.catalogRevision,
            availableWidth,
          ),
        );
        void synchronizeVisibleViewport(
          ScrollMetrics metrics,
          LibraryPreviewMovementDirection direction,
        ) {
          if (!context.mounted ||
              !TickerMode.getValuesNotifier(context).value.enabled) {
            return;
          }
          final localScrollOffset =
              metrics.pixels - virtualGeometry.leadingExtent;
          final visiblePosition = _positionAtOffset(
            entries,
            entryStartOffsets,
            localScrollOffset,
            metrics.viewportDimension,
            state.windowStartItemOffset,
            state.queryId,
            state.catalogRevision,
            availableWidth,
          );
          final visibleRange =
              state.timeline != null &&
                  virtualGeometry.isVirtualized &&
                  visiblePosition == null
              ? LibraryGalleryViewportFeedback.estimatedVisibleRangeFor(
                  virtualGeometry: virtualGeometry,
                  timeline: state.timeline!,
                  layoutShape: layoutShape,
                  scrollOffset: metrics.pixels,
                  viewportDimension: metrics.viewportDimension,
                  availableWidth: availableWidth,
                  thumbnailSize: thumbnailSize,
                  queryId: state.queryId,
                  revision: state.catalogRevision,
                )
              : LibraryGalleryViewportFeedback.visibleRangeFor(
                  layoutMetrics: layoutMetrics,
                  scrollOffset: localScrollOffset,
                  viewportDimension: metrics.viewportDimension,
                  queryId: state.queryId,
                  revision: state.catalogRevision,
                );
          if (visibleRange != null) {
            onVisibleRangeChanged?.call(visibleRange);
            controller.ensureVisibleRange(
              startItemOffset: visibleRange.startGlobalItemIndex,
              endItemOffsetExclusive: visibleRange.endGlobalItemIndexExclusive,
            );
          }
          LibraryGalleryViewportFeedback.updatePreviewDemand(
            controller: controller,
            state: state,
            layoutMetrics: layoutMetrics,
            scrollOffset: localScrollOffset,
            viewportDimension: metrics.viewportDimension,
            direction: direction,
            anchorGlobalItemIndex:
                visiblePosition?.globalItemIndex ?? state.windowStartItemOffset,
            previewEdgeFor: (asset, _) =>
                previewEdgesByLocation[asset.locationId] ?? 512,
          );
          if (visiblePosition != null) {
            onVisiblePositionChanged(visiblePosition);
          }
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          // A hidden viewer background still needs its resized return geometry.
          onLayoutChanged(layoutMetrics, virtualGeometry);
          if (!isActive ||
              !TickerMode.getValuesNotifier(context).value.enabled) {
            return;
          }
          if (scrollController.hasClients) {
            synchronizeVisibleViewport(
              scrollController.position,
              LibraryPreviewMovementDirection.idle,
            );
          }
        });
        final content = ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Stack(
            children: [
              LibraryGalleryInteraction(
                key: _LibraryGalleryInteractionKey(scrollController),
                state: state,
                scrollController: scrollController,
                geometry: virtualGeometry,
                onLoadPrevious: onLoadPrevious,
                onLoadNext: controller.loadNextPage,
                onMetricsChanged: (metrics) => synchronizeVisibleViewport(
                  metrics,
                  LibraryPreviewMovementDirection.idle,
                ),
                onPositionChanged: synchronizeVisibleViewport,
                child: KeyedSubtree(
                  key: const Key("library-photo-wall"),
                  child: CustomScrollView(
                    clipBehavior: Clip.none,
                    key: _LibraryGalleryScrollViewKey(scrollController),
                    controller: scrollController,
                    slivers: [
                      if (virtualGeometry.leadingExtent > 0)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            key: const Key("library-leading-placeholder"),
                            height: virtualGeometry.leadingExtent,
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          horizontalPadding,
                          18,
                          16,
                          72,
                        ),
                        sliver: LibraryExactExtentSliver.builder(
                          itemStartOffsets: entryStartOffsets,
                          contentExtent: _entryContentExtent(
                            entryStartOffsets,
                            entries.isEmpty ? 0 : entries.last.extent,
                          ),
                          layoutCorrection: layoutCorrection,
                          onLayoutCorrectionApplied: (generation) {
                            final transition = layoutTransition;
                            if (transition != null &&
                                generation ==
                                    (
                                      scope: "gallery-transition",
                                      value: transition.generation,
                                    )) {
                              onLayoutTransitionApplied?.call(
                                transition.generation,
                              );
                            }
                          },
                          addSemanticIndexes: false,
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            final offset =
                                virtualGeometry.leadingExtent +
                                18 +
                                entryStartOffsets[index];
                            if (entry.headerLabel case final label?) {
                              return LibraryGalleryMotionHeader(
                                label: label,
                                dateKey: entry.dateKey,
                                rect: Rect.fromLTWH(
                                  0,
                                  offset,
                                  availableWidth,
                                  entry.extent,
                                ),
                              );
                            }
                            if (entry.cells.isEmpty) {
                              return SizedBox(height: entry.extent);
                            }
                            return LibraryGalleryMotionRow(
                              extent: entry.extent,
                              width: availableWidth,
                              height: entry.rowHeight,
                              offset: offset,
                              cellWidths: [
                                for (final cell in entry.cells) cell.width,
                              ],
                              identityAt: (index) =>
                                  entry.cells[index].asset.galleryEntryId,
                              builder: (index, size) {
                                final asset = entry.cells[index].asset;
                                return LibraryPhotoTile(
                                  key: ValueKey(asset.galleryEntryId),
                                  asset: asset,
                                  width: size.width,
                                  height: size.height,
                                  isSelecting: isSelecting,
                                  isSelected: selection.contains(
                                    asset.selectionId,
                                  ),
                                  onOpen: onOpen,
                                  onToggleSelection: onToggleSelection,
                                  onViewInformation: onViewInformation,
                                  onCopyPath: onCopyPath,
                                  onRevealFile: onRevealFile,
                                  onFindRelated: onFindRelated,
                                );
                              },
                            );
                          },
                        ),
                      ),
                      if (virtualGeometry.trailingExtent > 0)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            key: const Key("library-trailing-placeholder"),
                            height: virtualGeometry.trailingExtent,
                          ),
                        ),
                      if (!virtualGeometry.isVirtualized &&
                          state.pageErrorMessage != null)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 72,
                            child: _buildNextPageStatus(context.l10n),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.previousPageErrorMessage != null)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Material(
                      elevation: 2,
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: TextButton.icon(
                          key: const Key("library-load-previous-button"),
                          onPressed: onLoadPrevious,
                          icon: const Icon(Symbols.refresh_rounded),
                          label: Text(context.l10n.retryLoading),
                        ),
                      ),
                    ),
                  ),
                ),
              if (virtualGeometry.isVirtualized &&
                  state.pageErrorMessage != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: Material(
                      elevation: 2,
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: _buildNextPageStatus(context.l10n),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return LibraryGalleryLayoutMotion(
          key: _LibraryGalleryMotionKey(scrollController),
          duplicatePublication: LibraryGalleryMotionPublication.forState(
            state,
            layoutIdentity: (layoutShape, thumbnailSize),
          ),
          contentOffset: const Offset(horizontalPadding, 0),
          queryIdentity: (
            state.queryId,
            state.catalogRevision,
            layoutShape,
            thumbnailSize,
          ),
          geometryIdentity: (availableWidth, layoutShape, thumbnailSize),
          scrollController: scrollController,
          scrollOffsetCorrection: layoutCorrection?.delta ?? 0,
          child: content,
        );
      },
    );
  }

  Widget _buildNextPageStatus(AppLocalizations strings) {
    return Center(
      child: OutlinedButton.icon(
        key: const Key("library-load-more-button"),
        onPressed: controller.loadNextPage,
        icon: const Icon(Symbols.refresh_rounded),
        label: Text(strings.retryLoading),
      ),
    );
  }

  static LibraryGalleryVisiblePosition? _positionAtOffset(
    List<LibraryGalleryLayoutEntry> entries,
    List<double> entryStartOffsets,
    double scrollOffset,
    double viewportDimension,
    int windowStartItemOffset,
    String queryId,
    BigInt? revision,
    double availableWidth,
  ) {
    if (entries.isEmpty || revision == null) {
      return null;
    }
    final contentEnd = 18 + entryStartOffsets.last + entries.last.extent;
    if (scrollOffset + viewportDimension <= 18 || scrollOffset >= contentEnd) {
      return null;
    }
    final anchorOffset = scrollOffset + viewportDimension * 0.5;
    final target = anchorOffset - 18;
    final activeIndex = _photoEntryIndexNearestOffset(
      entries,
      entryStartOffsets,
      target,
    );
    if (activeIndex == null) {
      return null;
    }
    final activeEntry = entries[activeIndex];
    final rowOffset = entryStartOffsets[activeIndex] + 18;
    final centerCellIndex = LibraryGalleryViewportAnchor.centerCellIndex([
      for (final cell in activeEntry.cells) cell.width,
    ], availableWidth);
    final itemIndex = activeEntry.startItemIndex + centerCellIndex;
    final fractions = LibraryGalleryAnchorFractions.capture(
      rowOffset: rowOffset,
      rowHeight: activeEntry.rowHeight,
      scrollOffset: scrollOffset,
      viewportExtent: viewportDimension,
      viewportFraction: 0.5,
    );
    return LibraryGalleryVisiblePosition(
      queryId: queryId,
      revision: revision,
      monthKey: activeEntry.monthKey,
      locationId: activeEntry.cells[centerCellIndex].asset.locationId,
      entryId: activeEntry.cells[centerCellIndex].asset.galleryEntryId,
      assetId: activeEntry.cells[centerCellIndex].asset.assetId,
      globalItemIndex: windowStartItemOffset + itemIndex,
      itemFraction: fractions.item,
      viewportFraction: fractions.viewport,
    );
  }

  static int? _photoEntryIndexNearestOffset(
    List<LibraryGalleryLayoutEntry> entries,
    List<double> entryStartOffsets,
    double target,
  ) {
    var lower = 0;
    var upper = entryStartOffsets.length;
    while (lower < upper) {
      final middle = lower + ((upper - lower) >> 1);
      if (entryStartOffsets[middle] <= target) {
        lower = middle + 1;
      } else {
        upper = middle;
      }
    }
    final initialIndex = (lower - 1).clamp(0, entries.length - 1).toInt();
    int? previousIndex;
    for (var index = initialIndex; index >= 0; index -= 1) {
      if (entries[index].cells.isNotEmpty && entries[index].rowHeight > 0) {
        previousIndex = index;
        break;
      }
    }
    int? nextIndex;
    for (var index = initialIndex; index < entries.length; index += 1) {
      if (entries[index].cells.isNotEmpty && entries[index].rowHeight > 0) {
        nextIndex = index;
        break;
      }
    }
    if (previousIndex == null && nextIndex == null) {
      return null;
    }

    double distanceToEntry(int index) {
      final top = entryStartOffsets[index];
      final bottom = top + entries[index].rowHeight;
      if (target < top) {
        return top - target;
      }
      if (target > bottom) {
        return target - bottom;
      }
      return 0;
    }

    if (previousIndex == null) {
      return nextIndex;
    }
    if (nextIndex == null) {
      return previousIndex;
    }
    return distanceToEntry(previousIndex) <= distanceToEntry(nextIndex)
        ? previousIndex
        : nextIndex;
  }

  static LibraryExactExtentLayoutCorrection? _layoutCorrectionForTransition({
    required LibraryGalleryLayoutTransition? transition,
    required LibraryState state,
    required List<LibraryGalleryLayoutEntry> entries,
    required LibraryGalleryLayoutMetrics metrics,
    required LibraryVirtualGalleryGeometry virtualGeometry,
    required double viewportExtent,
    required ScrollController scrollController,
    required LibraryGalleryPositionResolver? positionResolver,
    required LibraryGalleryVisiblePosition? fallbackPosition,
  }) {
    if (state.catalogRevision == null || entries.isEmpty) {
      return null;
    }
    final current = scrollController.hasClients
        ? scrollController.position
        : null;
    if (transition == null &&
        (current != null || virtualGeometry.leadingExtent == 0)) {
      return null;
    }
    final position = transition == null
        ? fallbackPosition
        : transition.resolvePosition(
            current: current,
            resolver: positionResolver,
            fallback: fallbackPosition,
          );
    final generation = transition == null
        ? (scope: "gallery-initial", value: state.queryId)
        : (scope: "gallery-transition", value: transition.generation);
    if (position == null) {
      return LibraryExactExtentLayoutCorrection(
        generation: generation,
        delta: 0,
      );
    }
    if (position.queryId != state.queryId ||
        position.revision != state.catalogRevision) {
      return null;
    }
    final localItemIndex = state.assets.indexWhere(
      (asset) => asset.galleryEntryId == position.entryId,
    );
    if (localItemIndex < 0) {
      return null;
    }
    final globalItemIndex = state.windowStartItemOffset + localItemIndex;
    if (globalItemIndex != position.globalItemIndex) {
      return null;
    }
    final rowOffset = metrics.offsetForGlobalItemIndex(globalItemIndex);
    if (rowOffset == null) {
      return null;
    }
    final row = LibraryGalleryLayoutEntry.photoRowForItemIndex(
      entries,
      localItemIndex,
    );
    if (row == null || row.rowHeight <= 0) {
      return null;
    }
    final target =
        virtualGeometry.leadingExtent +
        rowOffset +
        row.rowHeight * position.itemFraction -
        viewportExtent * position.viewportFraction;
    final maximum = (virtualGeometry.totalContentExtent - viewportExtent)
        .clamp(0, double.infinity)
        .toDouble();
    final boundedTarget = transition == null
        ? target.clamp(0, maximum).toDouble()
        : transition.constrainScrollOffset(
            current: current,
            imageOffset: target,
            maximum: maximum,
          );
    return LibraryExactExtentLayoutCorrection(
      generation: generation,
      delta:
          boundedTarget -
          (scrollController.hasClients
              ? scrollController.position.pixels
              : scrollController.initialScrollOffset),
    );
  }

  static List<double> _entryStartOffsets(
    List<LibraryGalleryLayoutEntry> entries,
  ) {
    final offsets = <double>[];
    var runningOffset = 0.0;
    for (final entry in entries) {
      offsets.add(runningOffset);
      runningOffset += entry.extent;
    }
    return offsets;
  }

  static double _entryContentExtent(
    List<double> entryStartOffsets,
    double lastEntryExtent,
  ) {
    if (entryStartOffsets.isEmpty) {
      return 0;
    }
    return entryStartOffsets.last + lastEntryExtent;
  }
}

class _ManifestLibraryGalleryWall extends StatefulWidget {
  const _ManifestLibraryGalleryWall({
    required this.state,
    required this.controller,
    required this.scrollController,
    required this.thumbnailSize,
    required this.layoutShape,
    required this.selection,
    required this.isSelecting,
    required this.isSidebarResizing,
    required this.manifest,
    required this.onOpen,
    required this.onToggleSelection,
    required this.onViewInformation,
    required this.onCopyPath,
    required this.onRevealFile,
    this.onFindRelated,
    required this.onVisiblePositionChanged,
    this.onVisibleRangeChanged,
    required this.onLoadPrevious,
    required this.onLayoutChanged,
    required this.initialQueryWidePosition,
    required this.layoutTransition,
    required this.onLayoutTransitionApplied,
    required this.positionResolver,
  });

  final LibraryState state;
  final LibraryController controller;
  final ScrollController scrollController;
  final GalleryThumbnailSize thumbnailSize;
  final GalleryLayoutShape layoutShape;
  final GallerySelection selection;
  final bool isSelecting;
  final bool isSidebarResizing;
  final LibraryGalleryLayoutManifest manifest;
  final ValueChanged<LibraryAsset> onOpen;
  final ValueChanged<LibraryAsset> onToggleSelection;
  final ValueChanged<LibraryAsset> onViewInformation;
  final ValueChanged<LibraryAsset> onCopyPath;
  final ValueChanged<LibraryAsset> onRevealFile;
  final ValueChanged<LibraryAsset>? onFindRelated;
  final ValueChanged<LibraryGalleryVisiblePosition> onVisiblePositionChanged;
  final ValueChanged<LibraryGalleryVisibleRange>? onVisibleRangeChanged;
  final Future<void> Function() onLoadPrevious;
  final LibraryGalleryVisiblePosition? initialQueryWidePosition;
  final LibraryGalleryLayoutTransition? layoutTransition;
  final ValueChanged<int>? onLayoutTransitionApplied;
  final LibraryGalleryPositionResolver? positionResolver;
  final void Function(
    LibraryGalleryLayoutMetrics metrics,
    LibraryVirtualGalleryGeometry virtualGeometry,
  )
  onLayoutChanged;

  @override
  State<_ManifestLibraryGalleryWall> createState() =>
      _ManifestLibraryGalleryWallState();
}

class _ManifestLibraryGalleryWallState
    extends State<_ManifestLibraryGalleryWall> {
  LibraryGalleryLayoutSnapshot? _snapshot;
  String? _layoutLocale;
  LibraryExactExtentLayoutCorrection? _layoutCorrection;
  var _layoutCorrectionGeneration = 0;
  var _isResizeFrameScheduled = false;
  double? _publishedViewportExtent;
  LibraryGalleryPendingReflow? _pendingReflow;
  final _resizeAnchor = LibraryGalleryResizeAnchor();
  LibraryGalleryViewportAnchor? _sidebarResizeAnchor;
  var _didApplyInitialPosition = false;

  @override
  void didUpdateWidget(covariant _ManifestLibraryGalleryWall oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rebound = identical(oldWidget.manifest, widget.manifest)
        ? _snapshot
        : _snapshot?.withCompatibleManifest(widget.manifest);
    if (rebound != null) {
      _snapshot = rebound;
      _resizeAnchor.rebindCompatibleManifest(rebound);
    }
    if (oldWidget.manifest.queryId != widget.manifest.queryId ||
        (oldWidget.manifest.revision != widget.manifest.revision &&
            rebound == null)) {
      _didApplyInitialPosition = false;
      _layoutCorrection = null;
    }
    if (widget.layoutTransition != null &&
        oldWidget.layoutTransition?.generation !=
            widget.layoutTransition?.generation) {
      _didApplyInitialPosition = false;
      _layoutCorrection = null;
    }
    if (!widget.isSidebarResizing ||
        oldWidget.manifest.queryId != widget.manifest.queryId ||
        oldWidget.manifest.revision != widget.manifest.revision ||
        oldWidget.thumbnailSize != widget.thumbnailSize ||
        oldWidget.state.query.sortKey != widget.state.query.sortKey) {
      _sidebarResizeAnchor = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = TickerMode.valuesOf(context).enabled;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!LibraryGalleryWall._hasUsableViewport(constraints)) {
          _pendingReflow = null;
          _layoutCorrection = null;
          return const SizedBox.shrink();
        }
        const horizontalPadding = LibraryGalleryWall._leadingHorizontalPadding;
        final availableWidth =
            constraints.maxWidth -
            LibraryGalleryWall._leadingHorizontalPadding -
            LibraryGalleryWall._trailingHorizontalPadding;
        if (!LibraryGalleryWall._hasUsableAvailableWidth(availableWidth)) {
          _pendingReflow = null;
          _layoutCorrection = null;
          return const SizedBox.shrink();
        }
        final snapshot = _snapshotFor(availableWidth, constraints.maxHeight);
        final canCompleteLayoutTransition = _prepareInitialPositionCorrection(
          snapshot,
          constraints.maxHeight,
        );
        final assetsByLocation = {
          for (final asset in widget.state.assets) asset.galleryEntryId: asset,
        };
        final loadedGeometry = snapshot.loadedWindowGeometry(
          startItemIndex: widget.state.windowStartItemOffset,
          itemCount: widget.state.assets.length,
        );
        final virtualGeometry = LibraryVirtualGalleryGeometry(
          totalContentExtent: snapshot.metrics.contentExtent,
          viewportExtent: constraints.maxHeight,
          leadingExtent: loadedGeometry.leading,
          loadedContentExtent: loadedGeometry.content,
          trailingExtent: loadedGeometry.trailing,
          windowStartItemOffset: widget.state.windowStartItemOffset,
          loadedItemCount: widget.state.assets.length,
          totalItemCount: widget.manifest.itemCount,
          queryId: widget.state.queryId,
        );
        widget.positionResolver?.update(
          queryId: widget.state.queryId,
          revision: widget.state.catalogRevision,
          resolve: (scrollOffset, viewportDimension) =>
              _positionAtOffset(snapshot, scrollOffset, viewportDimension),
        );
        final isPublishedLayout =
            (snapshot.availableWidth - availableWidth).abs() < 0.01;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              !isActive ||
              !TickerMode.getValuesNotifier(context).value.enabled) {
            return;
          }
          if (isPublishedLayout) {
            widget.onLayoutChanged(snapshot.metrics, virtualGeometry);
            _requestVisibleDetailRows(
              snapshot,
              direction: LibraryPreviewMovementDirection.idle,
            );
          }
        });
        final content = ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Stack(
            children: [
              LibraryGalleryInteraction(
                key: _LibraryGalleryInteractionKey(widget.scrollController),
                state: widget.state,
                scrollController: widget.scrollController,
                geometry: virtualGeometry,
                onLoadPrevious: widget.onLoadPrevious,
                onLoadNext: widget.controller.loadNextPage,
                onMetricsChanged: (metrics) {
                  if (isPublishedLayout) {
                    final position = _positionAtOffset(
                      snapshot,
                      metrics.pixels,
                      metrics.viewportDimension,
                    );
                    if (position != null) {
                      widget.onVisiblePositionChanged(position);
                    }
                    _requestVisibleDetailRows(
                      snapshot,
                      scrollMetrics: metrics,
                      direction: LibraryPreviewMovementDirection.idle,
                    );
                  }
                },
                onPositionChanged: (metrics, direction) {
                  final position = _positionAtOffset(
                    snapshot,
                    metrics.pixels,
                    metrics.viewportDimension,
                  );
                  if (position != null) {
                    widget.onVisiblePositionChanged(position);
                  }
                  _requestVisibleDetailRows(
                    snapshot,
                    scrollMetrics: metrics,
                    direction: direction,
                  );
                },
                child: KeyedSubtree(
                  key: const Key("library-photo-wall"),
                  child: CustomScrollView(
                    clipBehavior: Clip.none,
                    key: _LibraryGalleryScrollViewKey(widget.scrollController),
                    controller: widget.scrollController,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          horizontalPadding,
                          18,
                          16,
                          72,
                        ),
                        sliver: LibraryExactExtentSliver.builder(
                          itemStartOffsets: snapshot.entryStartOffsets,
                          contentExtent: LibraryGalleryWall._entryContentExtent(
                            snapshot.entryStartOffsets,
                            snapshot.entries.isEmpty
                                ? 0
                                : snapshot.entries.last.extent,
                          ),
                          layoutCorrection: _layoutCorrection,
                          onLayoutCorrectionApplied: (generation) {
                            final transition = widget.layoutTransition;
                            if (canCompleteLayoutTransition &&
                                transition != null &&
                                generation ==
                                    (
                                      scope: "gallery-transition",
                                      value: transition.generation,
                                    )) {
                              widget.onLayoutTransitionApplied?.call(
                                transition.generation,
                              );
                            }
                          },
                          addSemanticIndexes: false,
                          itemBuilder: (context, index) {
                            return _buildEntry(
                              context,
                              snapshot,
                              index,
                              assetsByLocation,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.state.previousPageErrorMessage != null)
                Positioned(
                  top: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Material(
                      elevation: 2,
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: TextButton.icon(
                          key: const Key("library-load-previous-button"),
                          onPressed: widget.onLoadPrevious,
                          icon: const Icon(Symbols.refresh_rounded),
                          label: Text(context.l10n.retryLoading),
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.state.pageErrorMessage != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: Material(
                      elevation: 2,
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: OutlinedButton.icon(
                          key: const Key("library-load-more-button"),
                          onPressed: widget.controller.loadNextPage,
                          icon: const Icon(Symbols.refresh_rounded),
                          label: Text(context.l10n.retryLoading),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return LibraryGalleryLayoutMotion(
          key: _LibraryGalleryMotionKey(widget.scrollController),
          duplicatePublication: LibraryGalleryMotionPublication.forState(
            widget.state,
            layoutIdentity: (widget.layoutShape, widget.thumbnailSize),
          ),
          contentOffset: const Offset(horizontalPadding, 0),
          queryIdentity: (
            widget.state.queryId,
            widget.state.catalogRevision,
            widget.layoutShape,
            widget.thumbnailSize,
          ),
          geometryIdentity: (
            snapshot.availableWidth,
            widget.layoutShape,
            widget.thumbnailSize,
          ),
          scrollController: widget.scrollController,
          scrollOffsetCorrection: _layoutCorrection?.delta ?? 0,
          child: content,
        );
      },
    );
  }

  LibraryGalleryLayoutSnapshot _snapshotFor(
    double availableWidth,
    double viewportExtent,
  ) {
    final locale = context.l10n.localeName;
    if (_layoutLocale != locale) {
      _snapshot = null;
      _layoutLocale = locale;
    }
    final current = _snapshot;
    if (current != null &&
        current.matches(
          otherManifest: widget.manifest,
          otherAvailableWidth: availableWidth,
          otherMinimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
          otherThumbnailSize: widget.thumbnailSize,
          otherLayoutShape: widget.layoutShape,
          otherSortKey: widget.state.query.sortKey,
          otherGrouping: LibraryGalleryGrouping.forQuery(widget.state.query),
        )) {
      // Header motion changes the viewport height without changing any photo row.
      // Preserve the existing anchor in this layout, without a deferred row animation.
      final previousExtent = _publishedViewportExtent;
      if (previousExtent != null &&
          (previousExtent - viewportExtent).abs() >= 0.01) {
        final target = _captureViewportAnchor(
          current,
          viewportFraction: 0.5,
        )?.scrollOffsetFor(current, viewportExtent);
        if (target != null && widget.scrollController.hasClients) {
          _layoutCorrection = LibraryExactExtentLayoutCorrection(
            generation: ++_layoutCorrectionGeneration,
            delta: target - widget.scrollController.position.pixels,
          );
        }
      }
      _publishedViewportExtent = viewportExtent;
      _pendingReflow = null;
      return current;
    }
    if (current != null &&
        LibraryGalleryWall._hasUsableAvailableWidth(current.availableWidth) &&
        current.canReplaceGeometry(
          otherManifest: widget.manifest,
          otherThumbnailSize: widget.thumbnailSize,
          otherLayoutShape: widget.layoutShape,
          otherSortKey: widget.state.query.sortKey,
          otherGrouping: LibraryGalleryGrouping.forQuery(widget.state.query),
        )) {
      _scheduleResizeSnapshot(availableWidth, viewportExtent);
      return current;
    }
    _pendingReflow = null;
    _layoutCorrection = null;
    _publishedViewportExtent = viewportExtent;
    return _snapshot = LibraryGalleryLayoutSnapshot.build(
      context.l10n,
      minimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
      manifest: widget.manifest,
      availableWidth: availableWidth,
      thumbnailSize: widget.thumbnailSize,
      layoutShape: widget.layoutShape,
      sortKey: widget.state.query.sortKey,
      grouping: LibraryGalleryGrouping.forQuery(widget.state.query),
    );
  }

  bool _prepareInitialPositionCorrection(
    LibraryGalleryLayoutSnapshot snapshot,
    double viewportExtent,
  ) {
    // A queued resize publishes its geometry and transition correction together.
    if (_pendingReflow != null) return false;
    if (_didApplyInitialPosition) {
      return widget.layoutTransition != null;
    }
    final transition = widget.layoutTransition;
    if (transition != null && !identical(snapshot.manifest, widget.manifest)) {
      return true;
    }
    final position = transition == null
        ? widget.initialQueryWidePosition
        : transition.resolvePosition(
            current: widget.scrollController.hasClients
                ? widget.scrollController.position
                : null,
            resolver: widget.positionResolver,
            fallback: widget.initialQueryWidePosition,
          );
    if (position == null) {
      _didApplyInitialPosition = true;
      if (transition != null) {
        _layoutCorrection = LibraryExactExtentLayoutCorrection(
          generation: (
            scope: "gallery-transition",
            value: transition.generation,
          ),
          delta: 0,
        );
      }
      return transition != null;
    }
    if (position.queryId != snapshot.manifest.queryId ||
        position.revision != snapshot.manifest.revision ||
        snapshot.manifest.itemCount == 0) {
      _didApplyInitialPosition = true;
      return false;
    }
    final target = LibraryGalleryViewportAnchor(
      queryId: position.queryId,
      revision: position.revision,
      locationId: position.locationId,
      entryId: position.entryId,
      globalItemIndex: position.globalItemIndex,
      itemFraction: position.itemFraction,
      viewportFraction: position.viewportFraction,
      scrollEdge: transition == null
          ? position.scrollEdge
          : transition.edgeForScrollPosition(
              widget.scrollController.hasClients
                  ? widget.scrollController.position
                  : null,
            ),
    ).scrollOffsetFor(snapshot, viewportExtent);
    if (target == null) {
      if (transition == null) {
        _didApplyInitialPosition = true;
      }
      return false;
    }
    _didApplyInitialPosition = true;
    final delta =
        target -
        (widget.scrollController.hasClients
            ? widget.scrollController.position.pixels
            : widget.scrollController.initialScrollOffset);
    if (delta.abs() < 0.001) {
      _layoutCorrection = LibraryExactExtentLayoutCorrection(
        generation: transition == null
            ? ++_layoutCorrectionGeneration
            : (scope: "gallery-transition", value: transition.generation),
        delta: 0,
      );
      return transition != null;
    }
    _layoutCorrectionGeneration += 1;
    _layoutCorrection = LibraryExactExtentLayoutCorrection(
      generation: transition == null
          ? _layoutCorrectionGeneration
          : (scope: "gallery-transition", value: transition.generation),
      delta: delta,
    );
    return transition != null;
  }

  void _requestVisibleDetailRows(
    LibraryGalleryLayoutSnapshot snapshot, {
    ScrollMetrics? scrollMetrics,
    required LibraryPreviewMovementDirection direction,
  }) {
    if (widget.state.assets.isEmpty ||
        !TickerMode.getValuesNotifier(context).value.enabled) {
      return;
    }
    final metrics =
        scrollMetrics ??
        (widget.scrollController.hasClients
            ? widget.scrollController.position
            : null);
    if (metrics == null ||
        !metrics.hasContentDimensions ||
        metrics.viewportDimension <= 0) {
      return;
    }
    final layoutMetrics = snapshot.metrics;
    final visibleRange = LibraryGalleryViewportFeedback.visibleRangeFor(
      layoutMetrics: layoutMetrics,
      scrollOffset: metrics.pixels,
      viewportDimension: metrics.viewportDimension,
      queryId: snapshot.manifest.queryId,
      revision: snapshot.manifest.revision,
    );
    if (visibleRange == null) {
      return;
    }
    widget.onVisibleRangeChanged?.call(visibleRange);
    final centerPosition = _positionAtOffset(
      snapshot,
      metrics.pixels,
      metrics.viewportDimension,
    );
    LibraryGalleryViewportFeedback.updatePreviewDemand(
      controller: widget.controller,
      state: widget.state,
      layoutMetrics: layoutMetrics,
      scrollOffset: metrics.pixels,
      viewportDimension: metrics.viewportDimension,
      direction: direction,
      anchorGlobalItemIndex:
          centerPosition?.globalItemIndex ?? visibleRange.startGlobalItemIndex,
      previewEdgeFor: (asset, itemIndex) {
        final size = snapshot.displaySizeForItemIndex(itemIndex);
        return libraryCoverPreviewSize(
          imageWidth: asset.width,
          imageHeight: asset.height,
          width: size.width,
          height: size.height,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        ).previewEdge;
      },
    );
    widget.controller.ensureVisibleRange(
      startItemOffset: visibleRange.startGlobalItemIndex,
      endItemOffsetExclusive: visibleRange.endGlobalItemIndexExclusive,
    );
  }

  void _scheduleResizeSnapshot(double availableWidth, double viewportExtent) {
    if (!LibraryGalleryWall._hasUsableAvailableWidth(availableWidth) ||
        !viewportExtent.isFinite ||
        viewportExtent <= 0) {
      return;
    }
    final current = _snapshot;
    final publishedViewportExtent = _publishedViewportExtent;
    final isWidthOnlyResize =
        current != null &&
        current.matchesInputs(
          otherManifest: widget.manifest,
          otherMinimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
          otherThumbnailSize: widget.thumbnailSize,
          otherLayoutShape: widget.layoutShape,
          otherSortKey: widget.state.query.sortKey,
          otherGrouping: LibraryGalleryGrouping.forQuery(widget.state.query),
        ) &&
        (current.availableWidth - availableWidth).abs() >= 0.01 &&
        publishedViewportExtent != null &&
        (publishedViewportExtent - viewportExtent).abs() < 0.01;
    if (current != null && isWidthOnlyResize && widget.isSidebarResizing) {
      _sidebarResizeAnchor ??= _captureViewportAnchor(
        current,
        viewportFraction: 0.0,
      );
    }
    final position = widget.scrollController.hasClients
        ? widget.scrollController.position
        : null;
    final transitionAnchor = widget.layoutTransition?.anchorForScrollPosition(
      position,
    );
    final anchor =
        transitionAnchor ??
        (current == null
            ? null
            : isWidthOnlyResize && widget.isSidebarResizing
            ? _sidebarResizeAnchor
            : _captureViewportAnchor(current, viewportFraction: 0.5));
    final pending = _pendingReflow;
    if (pending == null) {
      _pendingReflow = LibraryGalleryPendingReflow(
        availableWidth: availableWidth,
        viewportExtent: viewportExtent,
        anchor: anchor,
        position: position,
        transitionGeneration: widget.layoutTransition?.generation,
      );
    } else {
      pending.updateViewport(availableWidth, viewportExtent);
    }
    if (_isResizeFrameScheduled) {
      return;
    }
    _isResizeFrameScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _isResizeFrameScheduled = false;
      if (!mounted) {
        return;
      }
      final pending = _pendingReflow;
      _pendingReflow = null;
      if (pending == null) {
        return;
      }
      final pendingWidth = pending.availableWidth;
      final pendingViewportExtent = pending.viewportExtent;
      final current = _snapshot;
      final publishedViewportExtent = _publishedViewportExtent;
      if (current == null ||
          (current.matches(
                otherManifest: widget.manifest,
                otherAvailableWidth: pendingWidth,
                otherMinimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
                otherThumbnailSize: widget.thumbnailSize,
                otherLayoutShape: widget.layoutShape,
                otherSortKey: widget.state.query.sortKey,
                otherGrouping: LibraryGalleryGrouping.forQuery(
                  widget.state.query,
                ),
              ) &&
              publishedViewportExtent != null &&
              (publishedViewportExtent - pendingViewportExtent).abs() < 0.01)) {
        return;
      }
      final replacement =
          current.matches(
            otherManifest: widget.manifest,
            otherAvailableWidth: pendingWidth,
            otherMinimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
            otherThumbnailSize: widget.thumbnailSize,
            otherLayoutShape: widget.layoutShape,
            otherSortKey: widget.state.query.sortKey,
            otherGrouping: LibraryGalleryGrouping.forQuery(widget.state.query),
          )
          ? current
          : LibraryGalleryLayoutSnapshot.build(
              context.l10n,
              minimumCellWidth: LibraryGalleryCardMetrics.minimumWidth,
              manifest: widget.manifest,
              availableWidth: pendingWidth,
              thumbnailSize: widget.thumbnailSize,
              layoutShape: widget.layoutShape,
              sortKey: widget.state.query.sortKey,
              grouping: LibraryGalleryGrouping.forQuery(widget.state.query),
            );
      final position = widget.scrollController.hasClients
          ? widget.scrollController.position
          : null;
      final transition = widget.layoutTransition;
      final pendingAnchor = pending.resolveAnchor(
        snapshot: current,
        position: position,
        transitionGeneration: transition?.generation,
        transitionAnchor: transition?.anchorForScrollPosition(position),
      );
      final target = pendingAnchor?.scrollOffsetFor(
        replacement,
        pendingViewportExtent,
      );
      final delta = target == null || position == null
          ? null
          : target - position.pixels;
      LibraryExactExtentLayoutCorrection? publishedCorrection;
      setState(() {
        _snapshot = replacement;
        _publishedViewportExtent = pendingViewportExtent;
        _resizeAnchor.publish(pendingAnchor);
        if (widget.isSidebarResizing) {
          _sidebarResizeAnchor = pendingAnchor;
        }
        if (delta == null || (delta.abs() < 0.001 && transition == null)) {
          _layoutCorrection = null;
        } else {
          _didApplyInitialPosition = true;
          _layoutCorrectionGeneration += 1;
          _layoutCorrection = LibraryExactExtentLayoutCorrection(
            generation: transition == null
                ? _layoutCorrectionGeneration
                : (scope: "gallery-transition", value: transition.generation),
            delta: delta,
          );
          publishedCorrection = _layoutCorrection;
        }
      });
      if (publishedCorrection != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(_layoutCorrection, publishedCorrection)) {
            _layoutCorrection = null;
          }
        });
      }
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  LibraryGalleryViewportAnchor? _captureViewportAnchor(
    LibraryGalleryLayoutSnapshot snapshot, {
    required double viewportFraction,
  }) {
    if (!widget.scrollController.hasClients) {
      return null;
    }
    final position = widget.scrollController.position;
    if (!position.hasViewportDimension) {
      return null;
    }
    return _resizeAnchor.capture(
      snapshot,
      scrollOffset: position.pixels,
      viewportExtent: _publishedViewportExtent ?? position.viewportDimension,
      viewportFraction: viewportFraction,
    );
  }

  Widget _buildEntry(
    BuildContext context,
    LibraryGalleryLayoutSnapshot snapshot,
    int entryIndex,
    Map<String, LibraryAsset> assetsByLocation,
  ) {
    final entry = snapshot.entries[entryIndex];
    final offset = 18 + snapshot.entryStartOffsets[entryIndex];
    if (entry.headerLabel case final label?) {
      return LibraryGalleryMotionHeader(
        label: label,
        dateKey: entry.dateKey,
        rect: Rect.fromLTWH(0, offset, snapshot.availableWidth, entry.extent),
      );
    }
    if (!entry.isPhotoRow) {
      return SizedBox(height: entry.extent);
    }
    return LibraryGalleryMotionRow(
      extent: entry.extent,
      width: snapshot.availableWidth,
      height: entry.rowHeight,
      offset: offset,
      cellWidths: entry.cellWidths,
      identityAt: (index) =>
          snapshot.manifest.entryIdAt(entry.startItemIndex + index),
      builder: (index, size) => _buildCell(
        snapshot,
        entry.startItemIndex + index,
        size.width,
        size.height,
        assetsByLocation,
      ),
    );
  }

  Widget _buildCell(
    LibraryGalleryLayoutSnapshot snapshot,
    int itemIndex,
    double width,
    double height,
    Map<String, LibraryAsset> assetsByLocation,
  ) {
    final entryId = snapshot.manifest.entryIdAt(itemIndex);
    final asset = assetsByLocation[entryId];
    if (asset == null) {
      return _LibraryGalleryUnloadedSlot(
        key: ValueKey(entryId),
        width: width,
        height: height,
      );
    }
    return LibraryPhotoTile(
      key: ValueKey(entryId),
      asset: asset,
      width: width,
      height: height,
      isSelecting: widget.isSelecting,
      isSelected: widget.selection.contains(asset.selectionId),
      onOpen: widget.onOpen,
      onToggleSelection: widget.onToggleSelection,
      onViewInformation: widget.onViewInformation,
      onCopyPath: widget.onCopyPath,
      onRevealFile: widget.onRevealFile,
      onFindRelated: widget.onFindRelated,
    );
  }

  LibraryGalleryVisiblePosition? _positionAtOffset(
    LibraryGalleryLayoutSnapshot snapshot,
    double scrollOffset,
    double viewportDimension,
  ) {
    final anchor =
        _resizeAnchor.resolve(snapshot, scrollOffset, viewportDimension) ??
        LibraryGalleryViewportAnchor.capture(
          snapshot,
          scrollOffset: scrollOffset,
          viewportExtent: viewportDimension,
          viewportFraction: 0.5,
        );
    if (anchor == null) {
      return null;
    }
    return LibraryGalleryVisiblePosition(
      queryId: anchor.queryId,
      revision: anchor.revision,
      monthKey: anchor.monthKey,
      locationId: anchor.locationId,
      entryId: anchor.entryId,
      globalItemIndex: anchor.globalItemIndex,
      itemFraction: anchor.itemFraction,
      viewportFraction: anchor.viewportFraction,
    );
  }
}

class _LibraryGalleryUnloadedSlot extends StatelessWidget {
  const _LibraryGalleryUnloadedSlot({
    required this.width,
    required this.height,
    super.key,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
