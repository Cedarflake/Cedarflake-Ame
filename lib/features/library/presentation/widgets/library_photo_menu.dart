import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../domain/library_organization.dart";

Future<LibraryPhotoMenuAction?> showLibraryPhotoMenu({
  required BuildContext context,
  required RelativeRect position,
  required LibraryOrganizationDecision? decision,
  required bool canFindRelated,
  required bool busy,
  required bool filesBusy,
}) {
  final entries = _entries(context.l10n, decision, canFindRelated);
  return showAmePopupMenu<LibraryPhotoMenuAction>(
    context: context,
    position: position,
    labels: [for (final entry in entries) entry.label],
    items: [
      for (final entry in entries) ...[
        if (entry.action == LibraryPhotoMenuAction.copyPath ||
            entry.action == LibraryPhotoMenuAction.copyFile)
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        PopupMenuItem(
          value: entry.action,
          enabled:
              (!busy || !entry.action.changesOrganization) &&
              (!filesBusy || !entry.action.changesFiles),
          child: AmeMenuItemContent(icon: entry.icon, label: entry.label),
        ),
      ],
    ],
  );
}

List<_PhotoEntry> _entries(
  AppLocalizations strings,
  LibraryOrganizationDecision? decision,
  bool canFindRelated,
) => [
  _PhotoEntry(
    LibraryPhotoMenuAction.open,
    strings.open,
    Symbols.open_in_full_rounded,
  ),
  if (canFindRelated)
    _PhotoEntry(
      LibraryPhotoMenuAction.related,
      strings.findRelatedPhotos,
      Symbols.image_search_rounded,
    ),
  if (decision != null) ...[
    _PhotoEntry(
      LibraryPhotoMenuAction.favorite,
      decision.favorite ? strings.removeFavorite : strings.addFavorite,
      decision.favorite
          ? Symbols.heart_minus_rounded
          : Symbols.favorite_rounded,
    ),
    _PhotoEntry(
      LibraryPhotoMenuAction.album,
      _albumLabel(strings, decision),
      decision.album == null
          ? Symbols.bookmark_add_rounded
          : Symbols.drive_file_move_rounded,
    ),
    if (decision.album != null)
      _PhotoEntry(
        LibraryPhotoMenuAction.removeAlbum,
        strings.removeFromAlbum,
        Symbols.bookmark_remove_rounded,
      ),
  ],
  _PhotoEntry(
    LibraryPhotoMenuAction.information,
    strings.viewInformation,
    Symbols.info_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.copyFile,
    strings.copyToFolder,
    Symbols.content_copy_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.moveFile,
    strings.moveToFolder,
    Symbols.drive_file_move_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.renameFile,
    strings.rename,
    Symbols.edit_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.metadata,
    strings.editPhotoMetadata,
    Symbols.edit_note_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.privacy,
    strings.metadataPrivate,
    Symbols.privacy_tip_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.deleteFile,
    strings.deleteAction,
    Symbols.delete_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.copyPath,
    strings.copyPath,
    Symbols.content_copy_rounded,
  ),
  _PhotoEntry(
    LibraryPhotoMenuAction.reveal,
    strings.openInExplorer,
    Symbols.folder_open_rounded,
  ),
];

String _albumLabel(
  AppLocalizations strings,
  LibraryOrganizationDecision decision,
) {
  if (decision.hasConflict) return strings.chooseAlbum;
  if (decision.album != null) return strings.moveToAnotherAlbum;
  return strings.addToAlbum;
}

enum LibraryPhotoMenuAction {
  open,
  related,
  favorite,
  album,
  removeAlbum,
  information,
  copyFile,
  moveFile,
  renameFile,
  metadata,
  privacy,
  deleteFile,
  copyPath,
  reveal;

  bool get changesOrganization => switch (this) {
    favorite || album || removeAlbum => true,
    _ => false,
  };
  bool get changesFiles => switch (this) {
    copyFile ||
    moveFile ||
    renameFile ||
    metadata ||
    privacy ||
    deleteFile => true,
    _ => false,
  };
}

class _PhotoEntry {
  const _PhotoEntry(this.action, this.label, this.icon);
  final LibraryPhotoMenuAction action;
  final String label;
  final IconData icon;
}
