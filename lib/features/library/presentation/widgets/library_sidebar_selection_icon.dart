import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_transition_icon.dart";

class LibrarySidebarSelectionIcon extends StatelessWidget {
  const LibrarySidebarSelectionIcon({
    required this.icon,
    required this.name,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final Widget icon;
  final String name;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: AmeTooltip(
        message: selected
            ? context.l10n.deselectNamed(name)
            : context.l10n.selectNamed(name),
        child: IconButton(
          isSelected: selected,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(40),
            maximumSize: const Size.square(40),
            padding: const EdgeInsets.all(8),
          ),
          icon: AmeSelectionFlip(icon: icon, selected: selected),
        ),
      ),
    );
  }
}
