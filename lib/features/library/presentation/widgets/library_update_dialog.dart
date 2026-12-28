import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../application/library_update_controller.dart";
import "../../domain/library_models.dart";
import "library_path_text.dart";
import "library_source_navigation_tile.dart";

Future<List<LibraryRoot>?> showLibraryUpdateDialog({
  required BuildContext context,
  String? initialRootId,
}) {
  return showDialog<List<LibraryRoot>>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) => _LibraryUpdateDialog(
        roots: ref.watch(libraryUpdateSourcesProvider).roots,
        activeRootIds: ref.watch(libraryUpdatingRootIdsProvider),
        initialRootId: initialRootId,
      ),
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
  final _selected = <(String, String)>{};

  @override
  void initState() {
    super.initState();
    for (final root in widget.roots) {
      if (root.id == widget.initialRootId && _isSelectable(root)) {
        _selected.add((root.id, root.path));
      }
    }
  }

  @override
  void didUpdateWidget(_LibraryUpdateDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selected.retainAll({
      for (final root in widget.roots)
        if (_isSelectable(root)) (root.id, root.path),
    });
  }

  bool _isSelectable(LibraryRoot root) =>
      !widget.activeRootIds.contains(root.id) &&
      root.availability == LibraryRootAvailability.available;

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
              final isEnabled = _isSelectable(root);
              final path = displayLibraryPath(root.displayPath);
              final target = (root.id, root.path);
              return CheckboxListTile(
                shape: AmeChoiceTileStyle.shape,
                overlayColor: AmeChoiceTileStyle.controlOverlay,
                key: ValueKey("library-update-root-${root.id}"),
                value: _selected.contains(target),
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
                            _selected.add(target);
                          } else {
                            _selected.remove(target);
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
          onPressed: _selected.isEmpty
              ? null
              : () {
                  Navigator.of(context).pop([
                    for (final root in widget.roots)
                      if (_selected.contains((root.id, root.path))) root,
                  ]);
                },
          child: Text(context.l10n.updateLibrary),
        ),
      ],
    );
  }
}
