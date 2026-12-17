import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_localizations.dart";

class LibraryViewerMoreMenu extends StatefulWidget {
  const LibraryViewerMoreMenu({
    required this.builder,
    this.onCopyImage,
    this.onExtractText,
    this.onCopyPath,
    this.onRevealFile,
    this.onOpenDefaultApplication,
    this.onChooseApplication,
    this.onDelete,
    super.key,
  });

  final Widget Function(BuildContext, VoidCallback, FocusNode) builder;
  final VoidCallback? onCopyImage;
  final VoidCallback? onExtractText;
  final VoidCallback? onCopyPath;
  final VoidCallback? onRevealFile;
  final VoidCallback? onOpenDefaultApplication;
  final VoidCallback? onChooseApplication;
  final VoidCallback? onDelete;

  @override
  State<LibraryViewerMoreMenu> createState() => _LibraryViewerMoreMenuState();
}

enum _ViewerMenuAction {
  copyImage,
  extractText,
  copyPath,
  reveal,
  openDefault,
  chooseApp,
  delete,
}

class _LibraryViewerMoreMenuState extends State<LibraryViewerMoreMenu> {
  final _focus = FocusNode(debugLabel: "Viewer menu trigger");

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final actions = <_ViewerMenuAction, VoidCallback?>{
      _ViewerMenuAction.copyImage: widget.onCopyImage,
      _ViewerMenuAction.extractText: widget.onExtractText,
      _ViewerMenuAction.copyPath: widget.onCopyPath,
      _ViewerMenuAction.reveal: widget.onRevealFile,
      _ViewerMenuAction.openDefault: widget.onOpenDefaultApplication,
      _ViewerMenuAction.chooseApp: widget.onChooseApplication,
      _ViewerMenuAction.delete: widget.onDelete,
    };
    PopupMenuItem<_ViewerMenuAction> item(
      String key,
      _ViewerMenuAction action,
      String label,
      IconData icon, {
      String? shortcut,
    }) => PopupMenuItem(
      key: Key(key),
      value: action,
      enabled: actions[action] != null,
      child: AmeMenuItemContent(icon: icon, label: label, shortcut: shortcut),
    );
    return AmePopupMenuButton<_ViewerMenuAction>(
      openAboveAnchor: true,
      leadingIconWidth: AmeMenuMetrics.iconSize,
      labels: [
        strings.copy,
        strings.open,
        if (widget.onExtractText != null) strings.photoTextAction,
        strings.deleteAction,
      ],
      onSelected: (action) => actions[action]?.call(),
      builder: (context, open) => widget.builder(context, open, _focus),
      items: [
        AmePopupSubmenuItem(
          key: const Key("viewer-copy-submenu"),
          labels: [
            if (widget.onCopyImage != null) strings.copyPhoto,
            strings.copyPath,
          ],
          shortcuts: [if (widget.onCopyImage != null) "Ctrl+C"],
          items: [
            if (widget.onCopyImage != null)
              item(
                "viewer-copy-image",
                _ViewerMenuAction.copyImage,
                strings.copyPhoto,
                Symbols.content_copy_rounded,
                shortcut: "Ctrl+C",
              ),
            item(
              "viewer-copy-path",
              _ViewerMenuAction.copyPath,
              strings.copyPath,
              Symbols.link_rounded,
            ),
          ],
          child: AmeMenuItemContent(
            label: strings.copy,
            icon: Symbols.content_copy_rounded,
          ),
        ),
        AmePopupSubmenuItem(
          key: const Key("viewer-open-submenu"),
          labels: [
            strings.openInExplorer,
            strings.defaultApplication,
            strings.chooseAnotherApplication,
          ],
          items: [
            item(
              "viewer-reveal-file",
              _ViewerMenuAction.reveal,
              strings.openInExplorer,
              Symbols.folder_open_rounded,
            ),
            item(
              "viewer-open-default-application",
              _ViewerMenuAction.openDefault,
              strings.defaultApplication,
              Symbols.open_in_new_rounded,
            ),
            item(
              "viewer-choose-application",
              _ViewerMenuAction.chooseApp,
              strings.chooseAnotherApplication,
              Symbols.apps_rounded,
            ),
          ],
          child: AmeMenuItemContent(
            label: strings.open,
            icon: Symbols.folder_open_rounded,
          ),
        ),
        if (widget.onExtractText != null)
          item(
            "viewer-extract-text",
            _ViewerMenuAction.extractText,
            strings.photoTextAction,
            Symbols.text_snippet_rounded,
          ),
        item(
          "viewer-delete-file",
          _ViewerMenuAction.delete,
          strings.deleteAction,
          Symbols.delete_rounded,
        ),
      ],
    );
  }
}
