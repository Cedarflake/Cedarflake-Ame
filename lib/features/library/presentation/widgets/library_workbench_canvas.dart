import "package:material_ui/material_ui.dart";

import "../../../../app/messages/ame_message.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/gallery_layout_manifest.dart";
import "../../domain/library_state.dart";
import "../coordination/library_sort_rail_projection.dart";
import "../coordination/library_workbench_queries.dart";
import "../coordination/library_workbench_selection.dart";
import "../coordination/library_workbench_viewer.dart";
import "library_gallery_scroll_surface.dart";
import "library_gallery_states.dart";
import "library_gallery_wall.dart";
import "library_time_navigation.dart";

/// Binds the shared wall and its rail to one displayed result and scroll owner.
class LibraryWorkbenchCanvas extends StatelessWidget {
  const LibraryWorkbenchCanvas({
    required this.state,
    required this.workspace,
    required this.queries,
    required this.selection,
    required this.viewer,
    required this.layoutManifest,
    required this.isSidebarResizing,
    super.key,
  });

  final LibraryState state;
  final LibraryWorkspace workspace;
  final LibraryWorkbenchQueries queries;
  final LibraryWorkbenchSelection selection;
  final LibraryWorkbenchViewer viewer;
  final LibraryGalleryLayoutManifest? layoutManifest;
  final bool isSidebarResizing;

  @override
  Widget build(BuildContext context) {
    final geometry = queries.geometry;
    final controller = geometry.controller;
    if (state.assets.isEmpty) {
      return EmptyLibraryGallery(
        state: state,
        onImport: controller.chooseDirectoryAndScan,
      );
    }
    return ValueListenableBuilder(
      valueListenable: geometry.feedback.snapshot,
      child: LibraryGalleryWall(
        state: state,
        controller: controller,
        scrollController: geometry.scrollController,
        layoutShape: geometry.layoutShape,
        thumbnailSize: geometry.thumbnailSize,
        selection: selection.current,
        isSelecting: selection.isSelecting,
        isSidebarResizing: isSidebarResizing,
        onOpen: viewer.open,
        onToggleSelection: (asset) => selection.toggle(
          asset.selectionId,
          totalItems: libraryResultCount(geometry.readState()),
        ),
        onViewInformation: viewer.showInformation,
        onCopyPath: viewer.copyPath,
        onRevealFile: viewer.reveal,
        onFindRelated:
            workspace != LibraryWorkspace.quality && queries.search.available
            ? queries.search.findRelated
            : null,
        onVisiblePositionChanged: geometry.visiblePositionChanged,
        onVisibleRangeChanged: geometry.dimensions.updateVisibleRange,
        onLoadPrevious: geometry.feedback.loadPrevious,
        onLayoutChanged: geometry.layoutChanged,
        layoutManifest: layoutManifest,
        initialQueryWidePosition: geometry.initialPosition(state),
        layoutTransition: geometry.transition,
        onLayoutTransitionApplied: geometry.completeTransition,
        positionResolver: geometry.positionResolver,
      ),
      builder: (context, snapshot, gallery) {
        final activeSnapshot = snapshot?.matches(state) ?? false
            ? snapshot
            : null;
        return LibraryGalleryScrollSurface(
          controller: geometry.scrollController,
          usePositionRail: !state.query.isChronological,
          scrollIdentity: state.query,
          gallery: gallery!,
          sortProjection: LibrarySortRailProjection(
            timeline: state.timeline,
            metrics: activeSnapshot?.metrics,
          ),
          timeNavigation: !viewer.isOpen && state.query.isChronological
              ? LibraryTimeNavigation(
                  key: ValueKey<int>(viewer.timelineGeneration),
                  isLoading: state.isLoadingTimeline,
                  scrollController: geometry.scrollController,
                  layoutMetrics: activeSnapshot?.metrics,
                  timeline: state.timeline,
                  resolvedTimeAnchor: state.activeTimeAnchor,
                  layoutShape: geometry.layoutShape,
                  virtualGeometry: activeSnapshot?.virtualGeometry,
                  windowStartItemOffset: state.windowStartItemOffset,
                  loadedItemCount: state.assets.length,
                  onSeek: (bucket, offset) async {
                    final applied = await controller.jumpToTime(
                      bucket,
                      itemOffset: offset,
                    );
                    if (!context.mounted) return false;
                    if (!applied) {
                      final error = geometry
                          .readState()
                          .timeNavigationErrorMessage;
                      if (error != null) {
                        viewer.feedback.failure(AmeLabel.seekDateFailed, error);
                      }
                    }
                    return applied;
                  },
                  onBeginNavigation: geometry.beginTimelineNavigation,
                  onCancelSeek: controller.cancelTimeNavigation,
                  onPrefetch: (bucket, itemOffset) =>
                      controller.prefetchTime(bucket, itemOffset: itemOffset),
                )
              : null,
        );
      },
    );
  }
}
