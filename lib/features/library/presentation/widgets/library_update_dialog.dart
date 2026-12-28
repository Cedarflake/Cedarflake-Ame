import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../domain/library_models.dart";
import "library_path_text.dart";
import "library_source_navigation_tile.dart";

Future<List<LibraryRoot>?> showLibraryUpdateDialog({
  required BuildContext context,
  required List<LibraryRoot> roots,
  required Set<String> activeRootIds,
  String? initialRootId,
}) {
  return showDialog<List<LibraryRoot>>(
    context: context,
    builder: (context) => _LibraryUpdateDialog(
      roots: roots,
      activeRootIds: activeRootIds,
      initialRootId: initialRootId,
    ),
  );
}

class _LibraryUpdateDialog extends StatefulWidget {
  const _LibraryUpdateDialog({
    required this.roots,
    required this.activeRootIds,
    required this.initialRootId,
  });

  final List<LibraryRoot> roots;
  final Set<String> activeRootIds;
  final String? initialRootId;

  @override
  State<_LibraryUpdateDialog> createState() => _LibraryUpdateDialogState();
}

class _LibraryUpdateDialogState extends State<_LibraryUpdateDialog> {
  late final Set<String> _selectedRootIds;

  @override
  void initState() {
    super.initState();
    _selectedRootIds = {
      if (widget.initialRootId case final rootId?)
        if (_isSelectable(rootId)) rootId,
    };
  }

  bool _isSelectable(String rootId) {
    if (widget.activeRootIds.contains(rootId)) {
      return false;
    }
    return widget.roots.any(
      (root) =>
          root.id == rootId &&
          root.availability == LibraryRootAvailability.available,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AmeDialog(
      key: const Key("library-update-dialog"),
      title: context.l10n.updateLibrary,
      scrollable: false,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: AmeScrollMotion(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: widget.roots.length,
            itemBuilder: (context, index) {
              final root = widget.roots[index];
              final isActive = widget.activeRootIds.contains(root.id);
              final isAvailable =
                  root.availability == LibraryRootAvailability.available;
              final isEnabled = !isActive && isAvailable;
              final path = displayLibraryPath(root.displayPath);
              final isSelected = _selectedRootIds.contains(root.id);
              return CheckboxListTile(
                shape: AmeChoiceTileStyle.shape,
                overlayColor: AmeChoiceTileStyle.controlOverlay,
                key: ValueKey("library-update-root-${root.id}"),
                value: isSelected,
                enabled: isEnabled,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  librarySourceName(path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: switch ((isActive, isAvailable)) {
                  (true, _) => Text(context.l10n.updatingLibrary),
                  (false, false) => Text(context.l10n.sourceUnavailable),
                  (false, true) => LibraryPathText(text: path, path: path),
                },
                onChanged: isEnabled
                    ? (value) {
                        setState(() {
                          if (value ?? false) {
                            _selectedRootIds.add(root.id);
                          } else {
                            _selectedRootIds.remove(root.id);
                          }
                        });
                      }
                    : null,
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          key: const Key("library-update-confirm"),
          onPressed: _selectedRootIds.isEmpty
              ? null
              : () {
                  Navigator.of(context).pop([
                    for (final root in widget.roots)
                      if (_selectedRootIds.contains(root.id)) root,
                  ]);
                },
          child: Text(context.l10n.updateLibrary),
        ),
      ],
    );
  }
}
