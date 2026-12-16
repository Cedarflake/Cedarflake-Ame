import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "library_photo_index_controls.dart";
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

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: index,
      builder: (context, _) {
        final p = index.status;
        final failed = p.stage == LibraryIndexStage.failed;
        final canSearch = p.completed > 0 || widget.initial?.isNotEmpty == true;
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
              if (_ready)
                LibraryPhotoIndexControls(
                  index: index,
                  labels: (
                    id: "photo-text",
                    intro: strings.photoTextHelp,
                    prepare: strings.photoTextPrepare,
                    start: strings.photoTextInstall,
                    resume: strings.photoTextResume,
                    stopping: strings.photoTextStopping,
                    clear: strings.photoTextClear,
                    confirm: strings.photoTextRemoval,
                    impact: strings.photoTextRemovalBody,
                    progress: strings.photoTextProgress,
                  ),
                  onCleared: () {
                    if (widget.initial?.isNotEmpty == true) {
                      Navigator.pop(context, "");
                    }
                  },
                )
              else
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
