import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../application/library_file_operations.dart";
import "../../application/library_file_selection_scope.dart";
import "../../domain/library_file_operations.dart";
import "../../domain/library_organization_batch.dart";
import "../../domain/library_gallery_group.dart";
import "../library_file_strings.dart";
import "../coordination/library_file_action.dart";

class LibraryFileMenu extends ConsumerWidget {
  const LibraryFileMenu({
    required this.selection,
    required this.enabled,
    required this.onCommitted,
    super.key,
  });
  final LibraryOrganizationSelection selection;
  final bool enabled;
  final VoidCallback onCommitted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(libraryFileActionsProvider).busy;
    final actions = [
      _FileMenuAction.copy,
      _FileMenuAction.move,
      _FileMenuAction.rename,
      _FileMenuAction.metadata,
      _FileMenuAction.privacy,
      _FileMenuAction.delete,
      if (selection.query.hasGroupFilter) _FileMenuAction.cleanup,
    ];
    String label(_FileMenuAction action) => action == _FileMenuAction.cleanup
        ? (selection.query.groupFilter == LibraryGalleryGroupFilter.similar
              ? context.l10n.deleteSimilarPhotos
              : context.l10n.deleteDuplicatePhotos)
        : LibraryFileStrings.action(context.l10n, action.fileAction);
    return AmePopupMenuButton<_FileMenuAction>(
      labels: [for (final action in actions) label(action)],
      items: [
        for (final action in actions)
          PopupMenuItem(
            value: action,
            child: AmeMenuItemContent(
              label: label(action),
              icon: switch (action) {
                _FileMenuAction.metadata => Symbols.edit_note_rounded,
                _FileMenuAction.privacy => Symbols.privacy_tip_rounded,
                _FileMenuAction.rename => Symbols.edit_rounded,
                _FileMenuAction.copy => Symbols.content_copy_rounded,
                _FileMenuAction.move => Symbols.drive_file_move_rounded,
                _ => Symbols.delete_rounded,
              },
            ),
          ),
      ],
      onSelected: (action) async {
        final submitted = await showLibraryFileAction(
          context: context,
          ref: ref,
          selection: action == _FileMenuAction.cleanup
              ? LibraryCleanupInGallery(selection)
              : selectGalleryFilesForAction(
                  action: action.fileAction,
                  selection: selection,
                ),
          action: action.fileAction,
          initialRule: initialFileOrganizationRule(
            action: action.fileAction,
            query: selection.query,
          ),
        );
        final result = await submitted?.completion;
        if (context.mounted && (result?.published ?? 0) > 0) onCommitted();
      },
      builder: (context, openMenu) => TextButton.icon(
        onPressed: enabled && !busy ? openMenu : null,
        icon: const Icon(Symbols.folder_rounded),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.file),
            SizedBox(width: 4),
            Icon(Symbols.arrow_drop_down_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}

enum _FileMenuAction {
  copy,
  move,
  rename,
  metadata,
  privacy,
  delete,
  cleanup;

  LibraryFileAction get fileAction => switch (this) {
    copy => LibraryFileAction.copy,
    move => LibraryFileAction.move,
    rename => LibraryFileAction.rename,
    metadata => LibraryFileAction.editMetadata,
    privacy => LibraryFileAction.removePrivateMetadata,
    delete || cleanup => LibraryFileAction.recycle,
  };
}
