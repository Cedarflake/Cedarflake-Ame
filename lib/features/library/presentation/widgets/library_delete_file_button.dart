import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../domain/library_organization.dart";
import "library_delete_file_action.dart";

class LibraryDeleteFileButton extends StatelessWidget {
  const LibraryDeleteFileButton({
    required this.target,
    this.enabled = true,
    this.style,
    this.buttonKey,
    super.key,
  });

  final LibraryOrganizationTarget target;
  final bool enabled;
  final ButtonStyle? style;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) => LibraryDeleteFileAction(
    target: target,
    enabled: enabled,
    builder: (context, onDelete) => AmeTooltip(
      message: context.l10n.deleteAction,
      child: IconButton(
        key: buttonKey,
        style: style,
        onPressed: onDelete,
        icon: Icon(
          Symbols.delete_rounded,
          semanticLabel: context.l10n.deleteAction,
        ),
      ),
    ),
  );
}
