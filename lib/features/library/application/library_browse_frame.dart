import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_state.dart";
import "library_controller.dart";

/// The wall and filmstrip share a published window. Task feedback observes the
/// full controller separately, so progress counters never invalidate an image.
final libraryBrowseFrameProvider = Provider.autoDispose<LibraryState>((ref) {
  ref.watch(
    libraryControllerProvider.select((state) {
      final scan = state.primaryScanSnapshot;
      return (
        scope: (
          state.query,
          state.queryId,
          state.catalogRevision,
          state.catalogPath,
        ),
        window: (
          state.assets,
          state.roots,
          state.windowStartItemOffset,
          state.previousCursor,
          state.nextCursor,
          state.timeline,
          state.layoutManifest,
          state.organizationSummary,
          state.activeTimeAnchor,
          state.queryAnchorResolution,
        ),
        reads: (
          state.queryActivity,
          state.timeRead,
          state.isLoadingPage,
          state.isLoadingPreviousPage,
          state.isLoadingTimeline,
          state.isLoadingVisibleRange,
          state.pageErrorMessage,
          state.previousPageErrorMessage,
          state.timeNavigationErrorMessage,
        ),
        task: (
          state.taskKind,
          state.taskStatus,
          scan.scanId,
          scan.rootPath,
          scan.displayRootPath,
          scan.publication,
          state.removingRootId,
          state.isRemovalCommitted,
          state.rootRemovalCompletionSequence,
        ),
      );
    }),
  );
  return ref.read(libraryControllerProvider);
});
