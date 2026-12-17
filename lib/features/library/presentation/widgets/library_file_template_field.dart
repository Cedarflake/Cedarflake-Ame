import "dart:async";
import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../application/library_file_selection.dart";
import "../../application/library_file_templates.dart";
import "../coordination/library_file_pattern.dart";
import "../coordination/library_file_preview.dart";
import "../library_file_strings.dart";
import "library_file_pattern_composer.dart";
import "library_file_pattern_menu.dart";
import "library_file_preview_table.dart";
import "library_file_presets.dart";

class LibraryFileTemplateField extends ConsumerStatefulWidget {
  const LibraryFileTemplateField({
    required this.session,
    required this.rename,
    required this.onReviewed,
    required this.wide,
    required this.count,
    this.destination,
    super.key,
  });
  final LibraryFileSelectionSession session;
  final bool rename;
  final int count;
  final bool wide;
  final Widget? destination;
  final ValueChanged<String?> onReviewed;
  @override
  ConsumerState<LibraryFileTemplateField> createState() =>
      _LibraryFileTemplateFieldState();
}

class _LibraryFileTemplateFieldState
    extends ConsumerState<LibraryFileTemplateField> {
  late final _templates = LibraryFileTemplates(
    ref.read(libraryFileTemplateStoreProvider),
    rename: widget.rename,
  );
  bool _couldNotLoad = false;

  Future<void> _loadTemplates() async {
    if (_couldNotLoad) setState(() => _couldNotLoad = false);
    try {
      await _templates.load();
      if (mounted) setState(() {});
    } on Object {
      if (mounted) setState(() => _couldNotLoad = true);
    }
  }

  Future<void> _editPreset({String? remove}) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => FilePresetDialog(
        templates: _templates,
        pattern: _controller.text,
        remove: remove,
      ),
    );
    if (mounted && changed == true) setState(() {});
  }

  late final _controller = TextEditingController(
    text: widget.rename
        ? LibraryFilePattern.numberedDate
        : LibraryFilePattern.yearMonth,
  );
  late LibraryFilePattern _draft = LibraryFilePattern.parse(_controller.text);
  bool _manual = false;
  late final _preview = LibraryFilePreview(
    widget.session,
    rename: widget.rename,
    count: widget.count,
    onReviewed: widget.onReviewed,
  );
  void _compose(LibraryFilePattern value) {
    _draft = value;
    _controller.value = TextEditingValue(
      text: value.pattern,
      selection: TextSelection.collapsed(offset: value.pattern.length),
    );
    _preview.edit(value.pattern);
  }

  void _toggleMode() {
    setState(() {
      if (_manual && _draft.pattern != _controller.text) {
        _draft = LibraryFilePattern.parse(_controller.text);
      }
      _manual = !_manual;
    });
  }

  final _focus = FocusNode();
  final _previewKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    unawaited(_loadTemplates());
    _preview.addListener(_refresh);
    _preview.edit(_controller.text, initial: true);
  }

  void _refresh() => setState(() {});
  void _change(String text) => _preview.edit(text, typing: true);
  void _insert(String field) {
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : _controller.text.length;
    final end = selection.isValid ? selection.end : start;
    final text = _controller.text.replaceRange(start, end, field);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + field.length),
    );
    _focus.requestFocus();
    _change(text);
  }

  @override
  void dispose() {
    _preview.dispose();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    final entries = patternFields(strings)..remove(filePatternLiteral);
    final failure = _preview.failure;
    final missingName =
        widget.rename && !LibraryFilePattern.hasNameField(_controller.text);
    final error = switch (failure?.code) {
      null => null,
      "file_template_invalid" when missingName =>
        _manual ? strings.fileTemplateNeedsName : strings.filePartsNeedsName,
      "file_template_invalid" when !_manual => strings.filePartsInvalid,
      _ => LibraryFileStrings.failure(strings, failure),
    };
    final fieldError =
        _manual && failure?.code.startsWith("file_template_") == true;
    final edit = TextButton.icon(
      key: const Key("file-toggle-mode"),
      onPressed: _toggleMode,
      icon: Icon(
        _manual ? Symbols.widgets_rounded : Symbols.edit_rounded,
        size: 18,
      ),
      label: Text(_manual ? strings.filePartsCompose : strings.filePartsEdit),
    );
    final title = widget.rename
        ? strings.fileTemplateName
        : strings.fileTemplatePath;
    final reviewed =
        _templates.ready &&
        _controller.text.isNotEmpty &&
        !_preview.pending &&
        failure == null;
    final save = _couldNotLoad
        ? Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AmeDialogError(strings.filePatternReadFailed),
              TextButton(onPressed: _loadTemplates, child: Text(strings.retry)),
            ],
          )
        : TextButton.icon(
            key: const Key("file-save-template"),
            onPressed: reviewed ? _editPreset : null,
            icon: const Icon(Symbols.bookmark_add_rounded, size: 18),
            label: Text(strings.filePatternSave),
          );
    final inlineSave = widget.wide || _couldNotLoad ? null : save;
    final editor = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.destination case final options?) ...[
          options,
          const SizedBox(height: 12),
        ],
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(title, style: theme.textTheme.labelLarge),
            LibraryFilePatternPresets(
              templates: _templates,
              onChange: _compose,
              onRemove: (name) => _editPreset(remove: name),
            ),
          ],
        ),
        if (_manual) ...[
          FilePatternActions(
            options: {
              for (final entry in entries.entries)
                entry.key: (
                  label: "${entry.value.label}  ${entry.key}",
                  icon: entry.value.icon,
                ),
            },
            onSelected: _insert,
            label: strings.fileTemplateInsert,
            save: inlineSave,
            edit: edit,
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key("file-template-field"),
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            onChanged: _change,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              errorText: fieldError ? error : null,
              errorMaxLines: 3,
            ),
          ),
        ] else
          LibraryFilePatternComposer(
            edit: edit,
            save: inlineSave,
            draft: _draft,
            rename: widget.rename,
            onChange: _compose,
          ),
        if (!fieldError) ...[
          const SizedBox(height: 8),
          // Both modes share the taller hint so line wrapping cannot shift the preview.
          DefaultTextStyle.merge(
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            child: IndexedStack(
              index: _manual ? 1 : 0,
              alignment: AlignmentDirectional.topStart,
              children: [
                Text(switch (widget.rename) {
                  _ when _draft.fields.isEmpty => strings.filePartsEmpty,
                  false when _draft.depth >= LibraryFilePattern.maxLevels =>
                    strings.filePartsDepth,
                  true => strings.filePartsHint,
                  false => strings.filePartsLevelHint,
                }),
                Text(
                  widget.rename
                      ? strings.fileTemplateNameHelp
                      : strings.fileTemplatePathHelp,
                ),
              ],
            ),
          ),
        ],
        AmeDialogError.transition(fieldError ? null : error),
      ],
    );
    final results = LibraryFilePreviewTable(
      key: _previewKey,
      preview: _preview,
      wide: widget.wide,
    );
    if (widget.wide) {
      // The dialog measures its content before layout. Only the editor contributes
      // an intrinsic height. Lay out the lazy preview once that height is known.
      return Stack(
        children: [
          FileTemplateColumns(
            editor: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  264,
                  MediaQuery.sizeOf(context).height - 248,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: AmeScrollMotion(
                      child: SingleChildScrollView(
                        primary: true,
                        child: editor,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: save,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(child: FileTemplateColumns(preview: results)),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        editor,
        if (_couldNotLoad) save,
        const SizedBox(height: 8),
        results,
      ],
    );
  }
}

class FileTemplateColumns extends StatelessWidget {
  const FileTemplateColumns({this.editor, this.preview, super.key});

  final Widget? editor;
  final Widget? preview;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 45, child: editor ?? const SizedBox.shrink()),
      const SizedBox(width: 32),
      Expanded(flex: 55, child: preview ?? const SizedBox.shrink()),
    ],
  );
}
