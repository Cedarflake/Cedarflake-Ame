import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../coordination/library_browse_workspaces.dart";
import "library_file_history.dart";
import "library_quality_dialog.dart";

class LibraryOrganizeTools {
  const LibraryOrganizeTools({
    required this.navigation,
    required this.canBrowse,
    required this.quality,
    required this.onFilter,
  });

  final LibraryBrowseWorkspaces navigation;
  final bool canBrowse;
  final LibraryPhotoIndexController? quality;
  final ValueChanged<LibraryGalleryQuery> onFilter;

  Future<void> _quality(
    BuildContext context,
    LibraryPhotoIndexController index,
  ) async {
    final origin = navigation.selected;
    final reviewing = origin == LibraryWorkspace.review;
    final opening = reviewing
        ? navigation.surface.library.query
        : navigation.galleryQuery;
    final filter = await showLibraryQuality(
      context,
      index,
      filter: opening.metadataFilter,
    );
    if (!context.mounted || filter == null || origin != navigation.selected) {
      return;
    }
    if (reviewing) {
      if (!navigation.review.isActive ||
          opening != navigation.surface.library.query) {
        return;
      }
    } else {
      if (origin != LibraryWorkspace.duplicates ||
          opening != navigation.galleryQuery) {
        return;
      }
      await navigation.select(LibraryWorkspace.gallery);
      if (navigation.selected != LibraryWorkspace.gallery ||
          navigation.pendingQuery != null ||
          navigation.galleryQuery != opening) {
        return;
      }
    }
    if (filter != opening.metadataFilter) {
      onFilter(opening.copyWith(metadataFilter: filter));
    }
  }

  List<LibraryOrganizeAction> actions(BuildContext context) {
    final strings = context.l10n;
    return [
      if (quality case final index?)
        (
          key: "quality",
          label: strings.qualityTitle,
          icon: Symbols.center_focus_strong_rounded,
          run: canBrowse ? () => unawaited(_quality(context, index)) : null,
        ),
      (
        key: "review",
        label: strings.organizationMode,
        icon: Symbols.checklist_rounded,
        run: canBrowse
            ? () => unawaited(navigation.select(LibraryWorkspace.review))
            : null,
      ),
      (
        key: "history",
        label: strings.fileOperationHistory,
        icon: Symbols.history_rounded,
        run: () => unawaited(showLibraryFileHistory(context)),
      ),
    ];
  }
}

typedef LibraryOrganizeAction = ({
  String key,
  IconData icon,
  String label,
  VoidCallback? run,
});
