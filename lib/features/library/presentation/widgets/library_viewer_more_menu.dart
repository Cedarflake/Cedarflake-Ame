import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";

class LibraryViewerMoreMenu extends StatefulWidget {
  const LibraryViewerMoreMenu({
    required this.builder,
    this.onCopyImage,
    this.onCopyPath,
    this.onRevealFile,
    this.onOpenDefaultApplication,
    this.onChooseApplication,
    super.key,
  });

  final Widget Function(BuildContext, VoidCallback, FocusNode) builder;
  final VoidCallback? onCopyImage;
  final VoidCallback? onCopyPath;
  final VoidCallback? onRevealFile;
  final VoidCallback? onOpenDefaultApplication;
  final VoidCallback? onChooseApplication;

  @override
  State<LibraryViewerMoreMenu> createState() => _LibraryViewerMoreMenuState();
}

class _LibraryViewerMoreMenuState extends State<LibraryViewerMoreMenu> {
  final _controller = MenuController();
  final _focus = FocusNode(debugLabel: "viewer-more-menu");

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final animated = !MediaQuery.disableAnimationsOf(context);
    return MenuAnchor(
      controller: _controller,
      childFocusNode: _focus,
      useRootOverlay: true,
      consumeOutsideTap: true,
      animated: animated,
      alignmentOffset: const Offset(0, 4),
      reservedPadding: const EdgeInsets.all(AmeMenuMetrics.viewportPadding),
      menuChildren: [
        SubmenuButton(
          key: const Key("viewer-copy-submenu"),
          animated: animated,
          leadingIcon: const Icon(Symbols.content_copy_rounded),
          menuChildren: [
            if (widget.onCopyImage != null)
              MenuItemButton(
                key: const Key("viewer-copy-image"),
                leadingIcon: const Icon(Symbols.content_copy_rounded),
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyC,
                  control: true,
                ),
                onPressed: widget.onCopyImage,
                child: Text(strings.copyPhoto),
              ),
            MenuItemButton(
              key: const Key("viewer-copy-path"),
              leadingIcon: const Icon(Symbols.link_rounded),
              onPressed: widget.onCopyPath,
              child: Text(strings.copyPath),
            ),
          ],
          child: Text(strings.copy),
        ),
        SubmenuButton(
          key: const Key("viewer-open-submenu"),
          animated: animated,
          leadingIcon: const Icon(Symbols.folder_open_rounded),
          menuChildren: [
            MenuItemButton(
              key: const Key("viewer-reveal-file"),
              leadingIcon: const Icon(Symbols.folder_open_rounded),
              onPressed: widget.onRevealFile,
              child: Text(strings.openInExplorer),
            ),
            MenuItemButton(
              key: const Key("viewer-open-default-application"),
              leadingIcon: const Icon(Symbols.open_in_new_rounded),
              onPressed: widget.onOpenDefaultApplication,
              child: Text(strings.defaultApplication),
            ),
            MenuItemButton(
              key: const Key("viewer-choose-application"),
              leadingIcon: const Icon(Symbols.apps_rounded),
              onPressed: widget.onChooseApplication,
              child: Text(strings.chooseAnotherApplication),
            ),
          ],
          child: Text(strings.open),
        ),
      ],
      builder: (context, controller, child) => widget.builder(context, () {
        if (controller.isOpen) {
          controller.close();
        } else {
          controller.open();
        }
      }, _focus),
    );
  }
}
