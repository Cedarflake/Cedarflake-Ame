import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../../../app/window/ame_window_chrome.dart";
import "library_viewer_chrome.dart";

class LibraryViewerTopBar extends StatelessWidget {
  const LibraryViewerTopBar({
    required this.title,
    required this.onBack,
    this.backLabel,
    this.organizationActions,
    super.key,
  });

  final Widget title;
  final VoidCallback onBack;
  final String? backLabel;
  final Widget? organizationActions;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key("viewer-window-bar"),
      color: AmeWorkbenchSurfaces.of(context).chrome,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            const SizedBox(width: 8),
            AmeTooltip(
              message: "${backLabel ?? context.l10n.backToLibrary}（Esc）",
              child: IconButton(
                key: const Key("viewer-back-button"),
                onPressed: onBack,
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Expanded(
                      child: AmeWindowDragRegion(
                        key: const Key("viewer-window-drag-region"),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: DefaultTextStyle.merge(
                            style: Theme.of(context).textTheme.titleMedium,
                            child: title,
                          ),
                        ),
                      ),
                    ),
                    if (organizationActions case final actions?) ...[
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth / 2,
                        ),
                        child: actions,
                      ),
                      const VerticalDivider(
                        width: 24,
                        thickness: 1,
                        indent: 18,
                        endIndent: 18,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const AmeWindowCaptionControls(height: 64),
          ],
        ),
      ),
    );
  }
}

class LibraryViewerNavigationButton extends StatelessWidget {
  const LibraryViewerNavigationButton.previous({
    required this.onPressed,
    super.key,
  }) : isPrevious = true;

  const LibraryViewerNavigationButton.next({required this.onPressed, super.key})
    : isPrevious = false;

  final bool isPrevious;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = Center(
      child: AmeTooltip(
        message: isPrevious
            ? context.l10n.previousPhotoShortcut
            : context.l10n.nextPhotoShortcut,
        child: IconButton.filledTonal(
          key: Key(isPrevious ? "viewer-previous" : "viewer-next"),
          onPressed: onPressed,
          icon: Icon(
            isPrevious
                ? Symbols.chevron_left_rounded
                : Symbols.chevron_right_rounded,
          ),
        ),
      ),
    );
    return Positioned(
      left: isPrevious ? 20 : null,
      right: isPrevious ? null : 20,
      top: 0,
      bottom: 0,
      child: LibraryViewerChrome(child: button),
    );
  }
}
