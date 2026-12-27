import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_controller.dart";
import "../../application/library_platform_actions.dart";
import "../../application/library_update_controller.dart";
import "../../domain/library_folder_models.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../widgets/library_sidebar_root_removal_dialog.dart";
import "../widgets/library_update_dialog.dart";
import "../widgets/library_source_navigation_tile.dart";
import "library_workbench_notifications.dart";

/// Shares the same confirmation and rendered-feedback boundary between source
/// menus, notifications and retries. Only the controller can commit removal.
class LibrarySourceActions {
  const LibrarySourceActions(this.ref, this.controller, this.feedback);

  final WidgetRef ref;
  final LibraryController controller;
  final LibraryWorkbenchNotifications feedback;

  Future<void> chooseRootsToUpdate(LibraryRoot initialRoot) async {
    final libraryState = ref.read(libraryControllerProvider);
    if (libraryState.isBusy) {
      return;
    }
    final updateState = ref.read(libraryUpdateControllerProvider);
    final selectedRoots = await showLibraryUpdateDialog(
      context: ref.context,
      roots: libraryState.roots
          .where((root) => root.id != libraryState.retainedScanRootId)
          .toList(),
      activeRootIds: updateState.activeRootIds,
      initialRootId: initialRoot.id,
    );
    if (!ref.context.mounted ||
        selectedRoots == null ||
        selectedRoots.isEmpty) {
      return;
    }
    ref
        .read(libraryUpdateControllerProvider.notifier)
        .startUpdates(selectedRoots.map((root) => root.id));
  }

  Future<void> openRoot(LibraryRoot root) async {
    try {
      await ref.read(libraryPlatformActionsProvider).revealDirectory(root.path);
    } on Object catch (error) {
      if (ref.context.mounted) {
        feedback.failure(AmeLabel.openInExplorerFailed, error);
      }
    }
  }

  Future<void> openFolder(LibraryRoot root, LibraryFolder folder) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .revealLibraryFolder(root.path, folder.relativePath);
    } on Object catch (error) {
      if (ref.context.mounted) {
        feedback.failure(AmeLabel.openInExplorerFailed, error);
      }
    }
  }

  Future<void> confirmRemoveRoot(LibraryRoot root) async {
    final shouldRemove = await showDialog<bool>(
      context: ref.context,
      builder: (context) => AmeDialog(
        title: context.l10n.confirmRemoveFolder,
        content: Text(
          context.l10n.confirmRemoveFolderDetail(
            librarySourceName(root.displayPath),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.removeFromAme),
          ),
        ],
      ),
    );
    if (shouldRemove != true || !ref.context.mounted) {
      return;
    }
    await _removeRootAfterFeedback(root);
  }

  Future<void> _removeRootAfterFeedback(LibraryRoot root) async {
    final prepared = controller.prepareRootRemoval(root);
    if (prepared == null) {
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!ref.context.mounted) {
      controller.abandonRootRemoval(prepared);
      return;
    }
    final didRemove = await controller.executeRootRemoval(prepared);
    if (ref.context.mounted && didRemove) {
      feedback.success(
        AmeRemovedFolderMessage(librarySourceName(root.displayPath)),
      );
    }
  }

  Future<void> retry() async {
    final state = ref.read(libraryControllerProvider);
    if (state.taskKind == LibraryTaskKind.remove && !state.isRemovalCommitted) {
      for (final root in state.roots) {
        if (root.id == state.removingRootId) {
          await _removeRootAfterFeedback(root);
          return;
        }
      }
      return;
    }
    await controller.retry();
  }

  Future<Set<String>> removeRoots(List<LibraryRoot> roots) async {
    final removed = await showLibrarySidebarRootRemovalDialog(
      context: ref.context,
      roots: roots,
      controller: controller,
      readState: () => ref.read(libraryControllerProvider),
    );
    if (ref.context.mounted && removed.isNotEmpty) {
      feedback.success(AmeRemovedFoldersMessage(removed.length));
    }
    return removed;
  }
}
