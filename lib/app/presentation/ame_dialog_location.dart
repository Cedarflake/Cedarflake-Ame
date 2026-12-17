import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "ame_dialog.dart";
import "ame_localizations.dart";
import "ame_overlay_semantics.dart";

class AmeDialogLocation extends StatefulWidget {
  const AmeDialogLocation({
    required this.label,
    required this.path,
    required this.onOpen,
    super.key,
  });

  final String label;
  final String path;
  final Future<void> Function() onOpen;

  @override
  State<AmeDialogLocation> createState() => _AmeDialogLocationState();
}

class _AmeDialogLocationState extends State<AmeDialogLocation> {
  bool _opening = false;
  bool _failed = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _failed = false;
    });
    try {
      await widget.onOpen();
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AmeDialogField(
      label: widget.label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AmeDialogPath(
            path: widget.path,
            trailing: TextButton(
              onPressed: _opening ? null : _open,
              child: Text(
                _failed ? context.l10n.retry : context.l10n.openLocation,
              ),
            ),
          ),
          if (_failed)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: AmeDialogError(context.l10n.openLocationFailed),
            ),
        ],
      ),
    );
  }
}

String ameFolderName(String path) {
  final name = path
      .replaceFirst(RegExp(r"[\\/]+$"), "")
      .split(RegExp(r"[\\/]"))
      .last;
  return name.isEmpty || name.endsWith(":") ? path : name;
}

class AmeDialogPath extends StatelessWidget {
  const AmeDialogPath({
    required this.path,
    required this.trailing,
    this.alignment = AlignmentDirectional.centerStart,
    super.key,
  });

  final AlignmentGeometry alignment;

  final String path;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: alignment,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.folder_open_rounded),
                const SizedBox(width: 12),
                Flexible(
                  child: AmeTooltip(
                    message: path,
                    child: Text(
                      ameFolderName(path),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        trailing,
      ],
    );
  }
}
