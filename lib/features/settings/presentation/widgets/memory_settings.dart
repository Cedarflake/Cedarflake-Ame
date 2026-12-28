import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_dialog_location.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_transition_icon.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_tray.dart";
import "../../../library/application/on_this_day.dart";
import "../../application/ame_preferences.dart";
import "../../domain/album_preferences.dart";
import "settings_section.dart";

class MemorySettingsRow extends ConsumerWidget {
  const MemorySettingsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsRow(
    icon: Symbols.history_rounded,
    title: context.l10n.onThisDay,
    subtitle: Text(context.l10n.memorySettingsHelp),
    trailing: TextButton.icon(
      key: const Key("settings-memories"),
      onPressed: () => showAmeTray<void>(
        context: context,
        builder: (context) => _MemorySettings(
          initial: ref.read(amePreferencesControllerProvider).memories,
        ),
      ),
      icon: const Icon(Symbols.chevron_right_rounded),
      iconAlignment: IconAlignment.end,
      label: Text(context.l10n.memoryManage),
    ),
  );
}

class _MemorySettings extends ConsumerStatefulWidget {
  const _MemorySettings({required this.initial});
  final MemoryPreferences initial;

  @override
  ConsumerState<_MemorySettings> createState() => _MemorySettingsState();
}

class _MemorySettingsState extends ConsumerState<_MemorySettings> {
  late final _excluded = widget.initial.excludedRoots.toSet();
  late bool _skipScreenshots = widget.initial.skipScreenshots;
  bool _unhide = false;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final current = ref.read(amePreferencesControllerProvider);
    final next = MemoryPreferences(
      skipScreenshots: _skipScreenshots,
      excludedRoots: List.unmodifiable(_excluded.toList()..sort()),
      hiddenAssets: _unhide ? const [] : current.memories.hiddenAssets,
    );
    try {
      await ref
          .read(amePreferencesControllerProvider.notifier)
          .update(current.copyWith(memories: next));
      if (mounted) Navigator.of(context).pop();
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
    final folders = ref.watch(memoryFolderChoicesProvider);
    final strings = context.l10n;
    return AmeTray(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.onThisDay,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Flexible(
            child: AmeScrollMotion(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: folders.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile(
                          shape: AmeChoiceTileStyle.shape,
                          overlayColor: AmeChoiceTileStyle.controlOverlay,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                          ),
                          title: Text(strings.memorySkipScreenshots),
                          value: _skipScreenshots,
                          onChanged: _saving
                              ? null
                              : (value) =>
                                    setState(() => _skipScreenshots = value),
                        ),
                        if (widget.initial.hiddenAssets.isNotEmpty)
                          CheckboxListTile(
                            shape: AmeChoiceTileStyle.shape,
                            overlayColor: AmeChoiceTileStyle.controlOverlay,
                            contentPadding: const EdgeInsets.only(
                              left: 12,
                              right: 22,
                            ),
                            title: Text(strings.memoryUnhide),
                            value: _unhide,
                            onChanged: _saving
                                ? null
                                : (value) =>
                                      setState(() => _unhide = value ?? false),
                          ),
                        if (folders.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
                            child: Text(
                              strings.memorySkipFolders,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                      ],
                    );
                  }
                  final folder = folders[index - 1];
                  return _FolderChoice(
                    key: ValueKey(folder.id),
                    folder: folder,
                    selected: _excluded.contains(folder.id),
                    onToggle: _saving
                        ? null
                        : () => setState(() {
                            if (!_excluded.remove(folder.id)) {
                              _excluded.add(folder.id);
                            }
                          }),
                  );
                },
              ),
            ),
          ),
          AmeDialogError.transition(_failed ? strings.settingsSaveRetry : null),
          const SizedBox(height: 12),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                child: Text(strings.cancel),
              ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(strings.save),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FolderChoice extends StatefulWidget {
  const _FolderChoice({
    required this.folder,
    required this.selected,
    required this.onToggle,
    required super.key,
  });

  final MemoryFolderChoice folder;
  final bool selected;
  final VoidCallback? onToggle;

  @override
  State<_FolderChoice> createState() => _FolderChoiceState();
}

class _FolderChoiceState extends State<_FolderChoice> {
  bool _opening = false;
  String? _failedPath;

  Future<void> _reveal() async {
    final folder = widget.folder;
    final reveal = folder.reveal;
    if (_opening || reveal == null) return;
    setState(() {
      _opening = true;
      _failedPath = null;
    });
    try {
      await reveal();
    } on Object {
      if (mounted) setState(() => _failedPath = folder.path);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final folder = widget.folder;
    final name = ameFolderName(folder.path);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                checked: widget.selected,
                child: ListTile(
                  key: ValueKey("memory-folder-${folder.id}"),
                  enabled: widget.onToggle != null,
                  shape: AmeChoiceTileStyle.shape,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  horizontalTitleGap: 12,
                  minLeadingWidth: 24,
                  leading: AmeSelectionFlip(
                    selected: widget.selected,
                    icon: const Icon(Symbols.folder_rounded),
                  ),
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: name == folder.path
                      ? null
                      : AmeTooltip(
                          message: folder.path,
                          child: Text(
                            folder.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                  onTap: widget.onToggle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 6, right: 22),
              child: AmeTooltip.iconButton(
                message: context.l10n.openInExplorer,
                child: IconButton(
                  key: ValueKey("memory-reveal-${folder.id}"),
                  onPressed:
                      widget.onToggle == null ||
                          _opening ||
                          folder.reveal == null
                      ? null
                      : _reveal,
                  icon: const Icon(Symbols.folder_open_rounded, size: 20),
                ),
              ),
            ),
          ],
        ),
        if (_failedPath == folder.path)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 8),
            child: AmeDialogError(context.l10n.openInExplorerFailed),
          ),
      ],
    );
  }
}
