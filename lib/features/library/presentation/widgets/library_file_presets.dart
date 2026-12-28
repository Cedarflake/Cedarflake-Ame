import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_file_templates.dart";
import "../coordination/library_file_pattern.dart";
import "library_file_pattern_menu.dart";

typedef _Preset = ({String pattern, String? remove});

class LibraryFilePatternPresets extends StatelessWidget {
  const LibraryFilePatternPresets({
    required this.templates,
    required this.onChange,
    required this.onRemove,
    super.key,
  });

  final LibraryFileTemplates templates;
  final ValueChanged<LibraryFilePattern> onChange;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final rename = templates.rename;
    final choices = rename
        ? [
            LibraryFilePattern.numberedDate,
            "[name]_[NNN]",
            "[name]_[abc]",
            "${LibraryFilePattern.date}_[name]",
            "[source]_[NNN]",
          ]
        : [
            LibraryFilePattern.yearMonth,
            "[YYYY]/[MM]/[DD]",
            "[album]/[YYYY]/[MM]",
            "[category]/[YYYY]",
            "[source]/[YYYY]/[MM]",
          ];
    final fields = patternFields(strings);
    final entries = {
      for (final choice in choices)
        choice: LibraryFilePattern.parse(choice).fields
            .map(
              (f) => f == "[abc]" ? strings.filePartsLetters : fields[f]!.label,
            )
            .join(rename ? " + " : " › "),
    };
    final saved = templates.entries;
    return AmePopupMenuButton<_Preset>(
      labels: [...entries.values, ...saved.keys],
      hasContentIcon: saved.isNotEmpty,
      leadingIconWidth: saved.isEmpty ? 0 : 36,
      maximumHeight: filePatternMenuHeight(context),
      items: [
        for (final entry in saved.entries)
          PopupMenuItem(
            key: ValueKey("file-preset-${entry.key}"),
            value: (pattern: entry.value, remove: null),
            child: Row(
              children: [
                Expanded(
                  child: AmeMenuItemContent(
                    icon: Symbols.bookmark_rounded,
                    label: entry.key,
                  ),
                ),
                Builder(
                  builder: (menuContext) => AmeTooltip.iconButton(
                    message: strings.filePatternDelete,
                    child: IconButton(
                      key: ValueKey("file-preset-remove-${entry.key}"),
                      onPressed: () => Navigator.of(
                        menuContext,
                      ).pop<_Preset>((pattern: entry.value, remove: entry.key)),
                      icon: const Icon(Symbols.delete_rounded, size: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (saved.isNotEmpty)
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        for (final entry in entries.entries)
          PopupMenuItem(
            value: (pattern: entry.key, remove: null),
            child: Text(entry.value),
          ),
      ],
      onSelected: (choice) {
        if (choice.remove case final name?) {
          onRemove(name);
        } else {
          onChange(LibraryFilePattern.parse(choice.pattern));
        }
      },
      builder: (_, open) => TextButton.icon(
        key: const Key("file-presets"),
        onPressed: open,
        iconAlignment: IconAlignment.end,
        icon: const Icon(Symbols.arrow_drop_down_rounded, size: 18),
        label: Text(strings.filePartsPresets),
      ),
    );
  }
}

class FilePresetDialog extends StatefulWidget {
  const FilePresetDialog({
    required this.templates,
    required this.pattern,
    this.remove,
    super.key,
  });

  final LibraryFileTemplates templates;
  final String pattern;
  final String? remove;

  @override
  State<FilePresetDialog> createState() => _FilePresetDialogState();
}

class _FilePresetDialogState extends State<FilePresetDialog> {
  final _name = TextEditingController();
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit({String? replaceName}) async {
    if (_saving) return;
    final templates = widget.templates;
    final name = _name.text.trim();
    final remove = widget.remove;
    final replace = templates.entries.containsKey(name);
    if (remove == null &&
        ((replace && replaceName != name) ||
            !LibraryFileTemplates.validName(name) ||
            (!replace &&
                templates.entries.length >= LibraryFileTemplates.limit))) {
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      if (remove != null) {
        await templates.remove(remove);
      } else {
        await templates.save(name, widget.pattern, replace: replace);
      }
      if (mounted) Navigator.pop(context, true);
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final entries = widget.templates.entries;
    final name = _name.text.trim();
    final replace = entries.containsKey(name);
    final full = !replace && entries.length >= LibraryFileTemplates.limit;
    final remove = widget.remove;
    final valid =
        remove != null || (!full && LibraryFileTemplates.validName(name));
    final canSubmit = valid && !_saving;
    return PopScope(
      canPop: !_saving,
      child: AmeDialog(
        title: remove == null
            ? strings.filePatternSave
            : strings.filePatternDeleteConfirm(remove),
        content: AmeDialogBody(
          error: _failed
              ? (remove == null
                    ? strings.filePatternSaveFailed
                    : strings.filePatternDeleteFailed)
              : null,
          children: [
            if (remove != null)
              Text(
                entries[remove] ?? "",
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              )
            else
              TextField(
                key: const Key("file-preset-name"),
                autofocus: true,
                controller: _name,
                maxLength: LibraryFileTemplates.maxNameLength,
                readOnly: _saving,
                onSubmitted: (_) {
                  _submit();
                },
                onChanged: (_) => setState(() => _failed = false),
                decoration: InputDecoration(
                  labelText: strings.filePatternName,
                  helperText: replace ? strings.filePatternConflict : null,
                  helperMaxLines: 3,
                  errorText: full ? strings.filePatternLimit : null,
                  errorMaxLines: 3,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key("file-preset-confirm"),
            onPressed: canSubmit
                ? () => _submit(replaceName: replace ? name : null)
                : null,
            child: Text(
              remove != null
                  ? strings.deleteAction
                  : replace
                  ? strings.filePatternReplace
                  : strings.save,
              // The fill switches immediately, ahead of the inherited text animation.
              style: TextStyle(
                color: canSubmit
                    ? colors.onPrimary
                    : colors.onSurface.withValues(alpha: 0.38),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
