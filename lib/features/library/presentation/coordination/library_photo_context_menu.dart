import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_album_requests.dart";
import "../../application/library_controller.dart";
import "../../application/library_file_operations.dart";
import "../../application/library_file_selection_scope.dart";
import "../../domain/library_file_operations.dart";
import "../../application/library_organization.dart";
import "../../application/library_organization_actions.dart";
import "../../domain/library_organization.dart";
import "../../domain/library_organization_batch.dart";
import "../../domain/library_gallery_group.dart";
import "../widgets/library_album_picker.dart";
import "../widgets/library_photo_menu.dart";
import "library_file_action.dart";

class LibraryPhotoContextMenu {
  bool _isOpen = false;
  bool _disposed = false;
  LibraryAlbumMembership? _membership;

  void dispose() {
    _disposed = true;
    _membership?.dispose();
  }

  Future<void> open({
    required BuildContext context,
    required WidgetRef ref,
    required RelativeRect position,
    required LibraryOrganizationTarget target,
    required bool Function() isCurrent,
    required VoidCallback onOpen,
    required VoidCallback onInformation,
    required VoidCallback onCopyPath,
    required VoidCallback onReveal,
    LibraryGalleryGroupKey? groupKey,
    String? fileName,
    VoidCallback? onFindRelated,
  }) async {
    if (_disposed || _isOpen) return;
    _isOpen = true;
    final library = ref.read(libraryControllerProvider);
    final query = library.query;
    final catalogRevision = library.catalogRevision;
    bool owns() =>
        !_disposed &&
        context.mounted &&
        isCurrent() &&
        ref.read(libraryControllerProvider).query == query;
    try {
      LibraryOrganizationDecision? decision;
      try {
        final inspection = await ref.read(libraryOrganizationProvider).inspect([
          target,
        ]);
        decision = inspection.decisions.single;
      } on Object {
        if (!owns()) return;
        ref
            .read(ameNotificationControllerProvider.notifier)
            .publish(
              const AmeNotificationDraft(
                title: AmeLabel.albumsAndFavoritesUnavailable,
                message: AmeLabel.reopenMenuRetry,
                severity: AmeNotificationSeverity.error,
                dedupeKey: "photo-menu-inspection",
              ),
            );
      }
      if (!context.mounted || !owns()) return;
      if (decision != null) {
        ref
            .read(ameNotificationControllerProvider.notifier)
            .resolve("photo-menu-inspection");
      }
      final busy = ref.read(libraryOrganizationActionsProvider).saving;
      final filesBusy =
          ref.read(libraryFileActionsProvider).busy || catalogRevision == null;
      final action = await showLibraryPhotoMenu(
        context: context,
        position: position,
        decision: decision,
        canFindRelated: onFindRelated != null,
        busy: busy,
        filesBusy: filesBusy,
      );
      if (!context.mounted || !owns() || action == null) return;
      final commands = ref.read(libraryOrganizationActionsProvider.notifier);
      switch (action) {
        case LibraryPhotoMenuAction.open:
          onOpen();
        case LibraryPhotoMenuAction.information:
          onInformation();
        case LibraryPhotoMenuAction.copyPath:
          onCopyPath();
        case LibraryPhotoMenuAction.reveal:
          onReveal();
        case LibraryPhotoMenuAction.related:
          onFindRelated?.call();
        case LibraryPhotoMenuAction.copyFile:
        case LibraryPhotoMenuAction.moveFile:
        case LibraryPhotoMenuAction.renameFile:
        case LibraryPhotoMenuAction.metadata:
        case LibraryPhotoMenuAction.privacy:
        case LibraryPhotoMenuAction.deleteFile:
          final currentRevision = ref
              .read(libraryControllerProvider)
              .catalogRevision;
          if (currentRevision == null) return;
          final fileAction = switch (action) {
            LibraryPhotoMenuAction.copyFile => LibraryFileAction.copy,
            LibraryPhotoMenuAction.moveFile => LibraryFileAction.move,
            LibraryPhotoMenuAction.renameFile => LibraryFileAction.rename,
            LibraryPhotoMenuAction.metadata => LibraryFileAction.editMetadata,
            LibraryPhotoMenuAction.privacy =>
              LibraryFileAction.removePrivateMetadata,
            LibraryPhotoMenuAction.deleteFile => LibraryFileAction.recycle,
            _ => throw StateError("Expected a file action"),
          };
          await showLibraryFileAction(
            context: context,
            ref: ref,
            selection: selectGalleryFilesForAction(
              action: fileAction,
              selection: LibraryOrganizationSelection(
                query: query,
                catalogRevision: currentRevision,
                allMatching: false,
                assetIds: [groupKey?.entryId ?? target.assetId],
              ),
              location:
                  groupKey != null && fileAction == LibraryFileAction.recycle
                  ? null
                  : target,
            ),
            initialName: fileName,
            action: fileAction,
            initialRule: initialFileOrganizationRule(
              action: fileAction,
              query: query,
            ),
          );
        case LibraryPhotoMenuAction.favorite:
          await commands.favorite(target, !decision!.favorite);
        case LibraryPhotoMenuAction.removeAlbum:
          await commands.submit(LibraryAlbumRemovalRequest(target));
        case LibraryPhotoMenuAction.album:
          final current = decision!.album;
          final membership = LibraryAlbumMembershipSession([
            target,
          ], isMove: current != null);
          _membership = membership;
          await showLibraryAlbumPicker(
            context: context,
            actionLabel: current == null
                ? context.l10n.addToAlbum
                : context.l10n.moveToAnotherAlbum,
            actionIcon: current == null
                ? Symbols.bookmark_add_rounded
                : Symbols.drive_file_move_rounded,
            initialAlbum: current,
            currentAlbum: current,
            clearLabel: current == null ? null : context.l10n.removeFromAlbum,
            explanation: decision.hasConflict
                ? context.l10n.albumGroupConflict
                : null,
            conflictTarget: decision.hasConflict ? target : null,
            membership: membership,
          );
      }
    } finally {
      _membership?.dispose();
      _membership = null;
      _isOpen = false;
    }
  }
}
