import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_browse_admission.dart";
import "../../application/library_folder_controller.dart";
import "../../application/library_sidebar_order.dart";
import "../../application/library_source_availability.dart";
import "../../application/library_update_controller.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_sidebar_order.dart";
import "../../domain/library_state.dart";
import "../coordination/library_source_actions.dart";
import "../coordination/library_workbench_queries.dart";
import "../library_pending_source.dart";
import "library_navigation.dart";

class LibraryWorkbenchSources extends ConsumerWidget {
  const LibraryWorkbenchSources({
    required this.width,
    required this.workspace,
    required this.state,
    required this.awaitingWorkspace,
    required this.queries,
    required this.actions,
    super.key,
  });

  final double width;
  final LibraryWorkspace workspace;
  final LibraryState state;
  final bool awaitingWorkspace;
  final LibraryWorkbenchQueries queries;
  final LibrarySourceActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderTree = ref.watch(libraryFolderControllerProvider);
    final folderController = ref.read(libraryFolderControllerProvider.notifier);
    final updating = ref.watch(libraryUpdatingRootIdsProvider);
    final roots = ref.watch(libraryUpdateConfiguredRootsProvider);
    return ValueListenableBuilder(
      valueListenable: actions.feedback.snapshot,
      builder: (context, synchronization, _) => LibraryNavigation(
        isActive: workspace == LibraryWorkspace.gallery,
        isCompact: false,
        width: width,
        roots: roots,
        rootSynchronizationStatuses: synchronization.statusesForCatalog(
          state.catalogRevision,
        ),
        hasSynchronizationFailure: synchronization.lastErrorCode != null,
        selectedRootId: state.query.rootId,
        collection: state.query.collection,
        selectedFolderRelativePath: state.query.folderRelativePath,
        transientSource: LibraryPendingSource.fromState(state),
        folderTree: folderTree,
        isBusy: state.isBusy,
        isBrowseDisabled:
            awaitingWorkspace || !LibraryBrowseAdmission(state).canBrowse,
        updatingRootIds: updating,
        isAddingSourceDisabled:
            updating.isNotEmpty ||
            state.hasRetainedScan ||
            state.primaryScanSnapshot.hasUnresolvedPublication,
        addingSourceDisabledReason:
            LibraryPendingSource.addFolderDisabledReason(
              context.l10n,
              state.primaryScanSnapshot,
            ),
        retainedScanRootId: state.retainedScanRootId,
        onSelectLibrary: () => _select(),
        onSelectRoot: (root) => _select(root: root),
        onSelectFolder: (root, folder) =>
            _select(root: root, folder: folder.relativePath),
        onExpandFolder: (rootId, parent) =>
            _loadBranch(folderController, rootId, parent),
        onLoadMoreFolders: (rootId, parent) =>
            _loadBranch(folderController, rootId, parent, loadMore: true),
        onAddSource: () =>
            unawaited(actions.controller.chooseDirectoryAndScan()),
        onUpdateRoot: actions.chooseRootsToUpdate,
        onRelocateRoot: (root) =>
            unawaited(actions.controller.chooseDirectoryAndRelocate(root)),
        onOpenRoot: actions.openRoot,
        onOpenFolder: actions.openFolder,
        onRemoveRoot: actions.confirmRemoveRoot,
        onRemoveRoots: actions.removeRoots,
        onReorder: (move) => ref
            .read(librarySidebarOrderProvider)
            .move(LibrarySidebarKind.sourceFolders, move),
      ),
    );
  }

  void _select({LibraryRoot? root, String? folder}) {
    final query = state.query.copyWith(
      collection: const LibraryGalleryCollection.library(),
      rootId: root?.id,
      folderRelativePath: folder,
      includeDescendants: folder != null || state.query.includeDescendants,
    );
    unawaited(queries.apply(query, preserveGalleryPosition: false));
  }

  Future<void> _loadBranch(
    LibraryFolderController controller,
    String rootId,
    String parentRelativePath, {
    bool loadMore = false,
  }) async {
    final revision = state.catalogRevision;
    if (revision == null) {
      return;
    }
    await controller.loadBranch(
      catalogRevision: revision,
      rootId: rootId,
      parentRelativePath: parentRelativePath,
      loadMore: loadMore,
    );
  }
}
