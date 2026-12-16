import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../application/library_photo_index_controller.dart";
import "../../domain/library_photo_index.dart";
import "../coordination/library_search.dart";

Future<void> showLibraryPhotoText(
  BuildContext context, {
  LibrarySearch? search,
}) async {
  final index = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(libraryTextIndexProvider);
  if (index == null) return;
  final initial = search?.readQuery().metadataFilter.imageText;
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _PhotoTextDialog(index, initial),
  );
  if (result == null || search == null || !context.mounted) return;
  final query = search.readQuery();
  await search.changeFilters(
    query.copyWith(
      metadataFilter: query.metadataFilter.copyWith(
        imageText: result,
        imageTextCursor: index.status.cursor,
      ),
    ),
  );
}

class _PhotoTextDialog extends StatefulWidget {
  const _PhotoTextDialog(this.index, this.initial);
  final LibraryPhotoIndexController index;
  final String? initial;
  @override
  State<_PhotoTextDialog> createState() => _PhotoTextDialogState();
}

class _PhotoTextDialogState extends State<_PhotoTextDialog> {
  late final _input = TextEditingController(text: widget.initial);
  bool _invalid = false;
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    unawaited(
      widget.index.inspect().then((_) {
        if (mounted) setState(() => _ready = true);
      }),
    );
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _apply() {
    final text = _input.text.trim();
    if (text.runes.length > 128 ||
        text.runes.any((c) => c < 32 || c >= 127 && c <= 159)) {
      setState(() => _invalid = true);
      return;
    }
    if (text.isNotEmpty && widget.index.status.completed == 0) return;
    if (text.isEmpty && widget.initial == "") return;
    Navigator.of(context).pop(text);
  }

  Future<void> _clear() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AmeDialog(
        title: context.l10n.photoTextRemoval,
        content: Text(context.l10n.photoTextRemovalBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.photoTextClear),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await widget.index.disable(clear: true);
      if (mounted &&
          widget.index.status.stage == LibraryIndexStage.off &&
          widget.initial?.isNotEmpty == true) {
        Navigator.pop(context, "");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: index,
      builder: (context, _) {
        final p = index.status;
        final active = p.active;
        final idle = p.stage == LibraryIndexStage.off;
        final missing = idle && p.cursor == 0;
        final failed = p.stage == LibraryIndexStage.failed;
        final canSearch = p.completed > 0 || widget.initial?.isNotEmpty == true;
        final percent = p.packageSize == 0
            ? 0
            : (p.downloaded * 100 ~/ p.packageSize).clamp(0, 100);
        final label = switch (p.stage) {
          LibraryIndexStage.preparing => strings.photoTextPrepare,
          LibraryIndexStage.downloading => strings.photoTextDownloading(
            percent,
          ),
          LibraryIndexStage.waiting => strings.photoTextWaiting,
          LibraryIndexStage.stopping => strings.photoTextStopping,
          LibraryIndexStage.off when missing => strings.photoTextHelp,
          _ => strings.photoTextProgress(p.completed, p.total),
        };
        return AmeDialog(
          title: strings.photoTextTitle,
          content: AmeDialogBody(
            error: failed ? strings.photoTextFailure : null,
            children: [
              if (widget.initial != null && canSearch)
                TextField(
                  key: const Key("photo-text-query"),
                  controller: _input,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: strings.photoTextPrompt,
                    errorText: _invalid ? strings.photoTextLimit : null,
                  ),
                  onChanged: (_) {
                    if (_invalid) setState(() => _invalid = false);
                  },
                  onSubmitted: (_) => _apply(),
                ),
              if (_ready) ...[
                Text(label),
                if (p.stage == LibraryIndexStage.downloading ||
                    (p.stage == LibraryIndexStage.reading && p.total > 0))
                  AmeLinearProgress(
                    value: p.stage == LibraryIndexStage.downloading
                        ? percent / 100
                        : ((p.completed + p.skipped) / p.total).clamp(0, 1),
                    semanticsLabel: label,
                  ),
                if (p.skipped > 0) Text(strings.photoTextSkipped(p.skipped)),
                if (p.stage != LibraryIndexStage.stopping)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (active ||
                          (p.stage == LibraryIndexStage.finished &&
                              index.enabled))
                        TextButton(
                          key: const Key("pause-photo-text"),
                          onPressed: () => index.disable(),
                          child: Text(strings.pause),
                        ),
                      if (idle || failed || (!active && p.skipped > 0))
                        FilledButton.tonal(
                          key: const Key("enable-photo-text"),
                          onPressed: () =>
                              index.enable(retry: failed || p.skipped > 0),
                          child: Text(
                            failed || p.skipped > 0
                                ? strings.retry
                                : missing
                                ? strings.photoTextInstall
                                : strings.photoTextResume,
                          ),
                        ),
                      if (p.cursor > 0)
                        TextButton(
                          key: const Key("erase-photo-text"),
                          onPressed: _clear,
                          child: Text(strings.photoTextClear),
                        ),
                    ],
                  ),
              ] else
                Text(strings.photoTextPrepare),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.close),
            ),
            if (widget.initial != null && canSearch)
              ListenableBuilder(
                listenable: _input,
                builder: (context, _) => FilledButton(
                  key: const Key("submit-photo-text"),
                  onPressed: _input.text.trim().isEmpty && widget.initial == ""
                      ? null
                      : _apply,
                  child: Text(strings.photoTextFind),
                ),
              ),
          ],
        );
      },
    );
  }
}
