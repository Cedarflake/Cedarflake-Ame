import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../application/library_file_selection.dart";
import "../../domain/library_file_operations.dart";
import "../library_file_strings.dart";

class LibraryFileTemplateField extends StatefulWidget {
  const LibraryFileTemplateField({
    required this.session,
    required this.rename,
    required this.onReviewed,
    super.key,
  });
  final LibraryFileSelectionSession session;
  final bool rename;
  final ValueChanged<String?> onReviewed;
  @override
  State<LibraryFileTemplateField> createState() =>
      _LibraryFileTemplateFieldState();
}

class _LibraryFileTemplateFieldState extends State<LibraryFileTemplateField> {
  late final _controller = TextEditingController(
    text: widget.rename ? "[YYYY]-[MM]-[DD]_[NNN]" : "[YYYY]/[MM]",
  );
  final _focus = FocusNode();
  Timer? _timer;
  int _revision = 0;
  List<LibraryFileNamingExample> _examples = const [];
  LibraryFileFailure? _failure;
  @override
  void initState() {
    super.initState();
    unawaited(_readExamples());
  }

  void _change(String text) {
    ++_revision;
    _timer?.cancel();
    widget.onReviewed(null);
    setState(() {
      _examples = const [];
      _failure = null;
    });
    if (text.isNotEmpty) {
      _timer = Timer(const Duration(milliseconds: 190), _readExamples);
    }
  }

  Future<void> _readExamples() async {
    final revision = _revision;
    final pattern = _controller.text;
    try {
      final examples = await widget.session.namingExamples(
        pattern,
        rename: widget.rename,
      );
      if (!mounted || revision != _revision) return;
      setState(() => _examples = examples);
      if (examples.isNotEmpty) widget.onReviewed(pattern);
    } on Object catch (error) {
      if (!mounted || revision != _revision) return;
      setState(
        () => _failure = error is LibraryFileFailure
            ? error
            : LibraryFileFailure(
                "file_operation_preparation_failed",
                error.toString(),
              ),
      );
    }
  }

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
    _timer?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    final entries = {
      "[YYYY]": strings.fileTemplateYear,
      "[MM]": strings.fileTemplateMonth,
      "[DD]": strings.fileTemplateDay,
      "[NNN]": strings.fileTemplateCounter,
      "[name]": strings.fileTemplateOriginal,
      "[album]": strings.albumName,
      "[source]": strings.fileTemplateSource,
      "[category]": strings.fileTemplateCategory,
    };
    final labels = [
      for (final entry in entries.entries) "${entry.value}  ${entry.key}",
    ];
    final failure = _failure;
    final fieldError =
        failure?.code == "file_template_invalid" ||
        failure?.code == "file_template_missing";
    final missingName =
        widget.rename &&
        !_controller.text.contains(RegExp(r"\[(name|N{1,8})\]"));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key("file-template-field"),
          controller: _controller,
          focusNode: _focus,
          autofocus: widget.rename,
          onChanged: _change,
          decoration: InputDecoration(
            labelText: widget.rename
                ? strings.fileTemplateName
                : strings.fileTemplatePath,
            helperText: widget.rename
                ? strings.fileTemplateNameHelp
                : strings.fileTemplatePathHelp,
            helperMaxLines: 5,
            errorText: fieldError
                ? (missingName
                      ? strings.fileTemplateNeedsName
                      : LibraryFileStrings.failure(strings, failure))
                : null,
            errorMaxLines: 5,
            suffixIcon: AmePopupMenuButton<String>(
              labels: labels,
              items: [
                for (final (index, field) in entries.keys.indexed)
                  PopupMenuItem(
                    value: field,
                    child: AmeMenuItemContent(
                      label: labels[index],
                      icon: switch (field) {
                        "[YYYY]" ||
                        "[MM]" ||
                        "[DD]" => Symbols.calendar_today_rounded,
                        "[name]" => Symbols.image_rounded,
                        "[NNN]" => Symbols.tag_rounded,
                        "[album]" => Symbols.photo_album_rounded,
                        "[source]" => Symbols.folder_rounded,
                        _ => Symbols.category_rounded,
                      },
                    ),
                  ),
              ],
              onSelected: _insert,
              builder: (context, openMenu) => IconButton(
                tooltip: strings.fileTemplateInsert,
                onPressed: openMenu,
                icon: const Icon(Symbols.add_rounded),
              ),
            ),
          ),
        ),
        AmeDisclosure(
          child: _examples.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: AmeDialogField(
                    label: strings.fileTemplateSample,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final example in _examples)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: SelectableText(
                              widget.rename
                                  ? "${example.original}  →  ${example.destination}"
                                  : example.destination,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          strings.fileTemplateConflict,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        AmeDialogError.transition(
          failure == null || fieldError
              ? null
              : LibraryFileStrings.failure(strings, failure),
        ),
      ],
    );
  }
}
