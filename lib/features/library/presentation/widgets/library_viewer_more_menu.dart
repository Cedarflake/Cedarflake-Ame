import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_cascading_menu.dart";
import "../../../../app/presentation/ame_localizations.dart";

class LibraryViewerMoreMenu extends StatelessWidget {
  const LibraryViewerMoreMenu({
    required this.builder,
    this.onCopyImage,
    this.onCopyPath,
    this.onRevealFile,
    this.onOpenDefaultApplication,
    this.onChooseApplication,
    this.onDelete,
    super.key,
  });

  final Widget Function(BuildContext, VoidCallback, FocusNode) builder;
  final VoidCallback? onCopyImage;
  final VoidCallback? onCopyPath;
  final VoidCallback? onRevealFile;
  final VoidCallback? onOpenDefaultApplication;
  final VoidCallback? onChooseApplication;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AmeCascadingMenuButton(
      builder: builder,
      entries: [
        AmeMenuEntry.submenu(
          key: const Key("viewer-copy-submenu"),
          label: strings.copy,
          icon: Symbols.content_copy_rounded,
          children: [
            if (onCopyImage != null)
              AmeMenuEntry.action(
                key: const Key("viewer-copy-image"),
                label: strings.copyPhoto,
                icon: Symbols.content_copy_rounded,
                shortcut: "Ctrl+C",
                onSelected: onCopyImage,
              ),
            AmeMenuEntry.action(
              key: const Key("viewer-copy-path"),
              label: strings.copyPath,
              icon: Symbols.link_rounded,
              onSelected: onCopyPath,
            ),
          ],
        ),
        AmeMenuEntry.submenu(
          key: const Key("viewer-open-submenu"),
          label: strings.open,
          icon: Symbols.folder_open_rounded,
          children: [
            AmeMenuEntry.action(
              key: const Key("viewer-reveal-file"),
              label: strings.openInExplorer,
              icon: Symbols.folder_open_rounded,
              onSelected: onRevealFile,
            ),
            AmeMenuEntry.action(
              key: const Key("viewer-open-default-application"),
              label: strings.defaultApplication,
              icon: Symbols.open_in_new_rounded,
              onSelected: onOpenDefaultApplication,
            ),
            AmeMenuEntry.action(
              key: const Key("viewer-choose-application"),
              label: strings.chooseAnotherApplication,
              icon: Symbols.apps_rounded,
              onSelected: onChooseApplication,
            ),
          ],
        ),
        AmeMenuEntry.action(
          key: const Key("viewer-delete-file"),
          label: strings.deleteAction,
          icon: Symbols.delete_rounded,
          onSelected: onDelete,
        ),
      ],
    );
  }
}
