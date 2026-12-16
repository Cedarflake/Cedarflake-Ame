import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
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
                          title: Text(strings.memorySkipScreenshots),
                          value: _skipScreenshots,
                          onChanged: _saving
                              ? null
                              : (value) =>
                                    setState(() => _skipScreenshots = value),
                        ),
                        if (widget.initial.hiddenAssets.isNotEmpty)
                          CheckboxListTile(
                            title: Text(strings.memoryUnhide),
                            value: _unhide,
                            onChanged: _saving
                                ? null
                                : (value) =>
                                      setState(() => _unhide = value ?? false),
                          ),
                        if (folders.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            child: Text(
                              strings.memorySkipFolders,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                      ],
                    );
                  }
                  final folder = folders[index - 1];
                  return CheckboxListTile(
                    title: Text(
                      folder.path,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    value: _excluded.contains(folder.id),
                    onChanged: _saving
                        ? null
                        : (value) => setState(() {
                            if (value == true) {
                              _excluded.add(folder.id);
                            } else {
                              _excluded.remove(folder.id);
                            }
                          }),
                  );
                },
              ),
            ),
          ),
          if (_failed)
            Text(
              strings.settingsSaveRetry,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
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
