import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_workbench_controller.dart";
import "library_browse_workspaces.dart";

class LibraryOrganizeTools {
  const LibraryOrganizeTools({
    required this.navigation,
    required this.canBrowse,
    required this.canNavigate,
    required this.quality,
  });

  final LibraryBrowseWorkspaces navigation;
  final bool canBrowse;
  final bool canNavigate;
  final LibraryPhotoIndexController? quality;

  List<LibraryOrganizeAction> actions(BuildContext context) {
    final strings = context.l10n;
    return [
      if (quality != null)
        (
          key: "quality",
          selected: navigation.selected == LibraryWorkspace.quality,
          label: strings.qualityTitle,
          icon: Symbols.center_focus_strong_rounded,
          run: canNavigate
              ? () => unawaited(navigation.select(LibraryWorkspace.quality))
              : null,
        ),
      (
        key: "review",
        selected: navigation.selected == LibraryWorkspace.review,
        label: strings.organizationMode,
        icon: Symbols.checklist_rounded,
        run: canNavigate
            ? () => unawaited(navigation.select(LibraryWorkspace.review))
            : null,
      ),
      (
        key: "history",
        selected: navigation.selected == LibraryWorkspace.fileHistory,
        label: strings.fileOperationHistory,
        icon: Symbols.history_rounded,
        run: () => unawaited(navigation.select(LibraryWorkspace.fileHistory)),
      ),
    ];
  }
}

typedef LibraryOrganizeAction = ({
  String key,
  bool selected,
  IconData icon,
  String label,
  VoidCallback? run,
});
