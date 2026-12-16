import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_menu_choice.dart";
import "../coordination/library_file_pattern.dart";

typedef PatternOption = ({String label, IconData icon});
const filePatternLiteral = "literal";

Map<String, PatternOption> patternFields(AppLocalizations strings) => {
  filePatternLiteral: (
    label: strings.filePartsText,
    icon: Symbols.text_fields_rounded,
  ),
  LibraryFilePattern.date: (
    label: strings.date,
    icon: Symbols.calendar_today_rounded,
  ),
  LibraryFilePattern.sequence: (
    label: strings.filePartsSequence,
    icon: Symbols.tag_rounded,
  ),
  "[abc]": (label: strings.filePartsLower, icon: Symbols.abc_rounded),
  "[ABC]": (label: strings.filePartsUpper, icon: Symbols.abc_rounded),
  LibraryFilePattern.original: (
    label: strings.fileTemplateOriginal,
    icon: Symbols.image_rounded,
  ),
  "[YYYY]": (
    label: strings.fileTemplateYear,
    icon: Symbols.calendar_today_rounded,
  ),
  "[MM]": (
    label: strings.fileTemplateMonth,
    icon: Symbols.calendar_month_rounded,
  ),
  "[DD]": (label: strings.fileTemplateDay, icon: Symbols.today_rounded),
  "[album]": (label: strings.albumName, icon: Symbols.photo_album_rounded),
  "[source]": (label: strings.fileTemplateSource, icon: Symbols.folder_rounded),
  "[category]": (
    label: strings.fileTemplateCategory,
    icon: Symbols.category_rounded,
  ),
};

class FilePatternMenu extends StatelessWidget {
  const FilePatternMenu({
    required this.options,
    required this.onSelected,
    required this.builder,
    this.dividerAt,
    super.key,
  });
  final Map<String, PatternOption> options;
  final int? dividerAt;
  final ValueChanged<String> onSelected;
  final AmePopupMenuButtonBuilder builder;

  @override
  Widget build(BuildContext context) => AmePopupMenuButton<String>(
    labels: options.values.map((e) => e.label),
    leadingIconWidth: AmeMenuMetrics.iconSize,
    items: [
      for (final (index, entry) in options.entries.indexed) ...[
        if (index == dividerAt)
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        PopupMenuItem(
          value: entry.key,
          key: ValueKey("file-part-${entry.key}"),
          child: AmeMenuItemContent(
            label: entry.value.label,
            icon: entry.value.icon,
          ),
        ),
      ],
    ],
    onSelected: onSelected,
    builder: builder,
  );
}

class FilePatternLiteralDialog extends StatefulWidget {
  const FilePatternLiteralDialog({
    required this.initial,
    required this.separator,
    super.key,
  });
  final String initial;
  final bool separator;
  @override
  State<FilePatternLiteralDialog> createState() => _LiteralState();
}

class _LiteralState extends State<FilePatternLiteralDialog> {
  late final _text = TextEditingController(text: widget.initial);
  bool _error = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (!LibraryFilePattern.validLiteral(_text.text) ||
        (!widget.separator && _text.text.trim().isEmpty)) {
      setState(() => _error = true);
      return;
    }
    Navigator.pop(context, _text.text);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AmeDialog(
      title: widget.separator
          ? strings.filePartsSeparator
          : strings.filePartsText,
      content: TextField(
        key: const Key("file-part-literal-input"),
        autofocus: true,
        controller: _text,
        onChanged: (_) {
          if (_error) setState(() => _error = false);
        },
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          errorText: _error ? strings.filePartsInvalid : null,
          errorMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(strings.save)),
      ],
    );
  }
}

class FilePatternJoin extends StatelessWidget {
  const FilePatternJoin({
    required this.current,
    required this.allowLevel,
    required this.onChange,
    super.key,
  });
  final String current;
  final bool allowLevel;
  final ValueChanged<String> onChange;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final level = LibraryFilePattern.isLevel(current);
    final options = <String, String>{
      if (allowLevel || level) "/": strings.filePartsNext,
      "": strings.filePartsNone,
      " ": strings.filePartsSpace,
      "_": "_   ${strings.filePartsUnderscore}",
      "-": "-   ${strings.filePartsDash}",
      ".": ".   ${strings.filePartsPeriod}",
      filePatternLiteral: strings.filePartsCustom,
    };
    final selected = switch (current) {
      _ when level => "/",
      _ when options.containsKey(current) => current,
      _ => filePatternLiteral,
    };
    return AmePopupMenuButton<String>(
      leadingIconWidth: AmeMenuMetrics.selectionIndicatorSlotWidth,
      labels: options.values,
      hasContentIcon: false,
      initialValue: selected,
      items: [
        for (final entry in options.entries)
          ameMenuChoice(
            key: ValueKey("file-separator-${entry.key}"),
            value: entry.key,
            label: entry.value,
            isSelected: entry.key == selected,
          ),
      ],
      onSelected: (value) async {
        if (value != filePatternLiteral) {
          onChange(value);
          return;
        }
        final literal = await showDialog<String>(
          context: context,
          builder: (_) => FilePatternLiteralDialog(
            initial: selected == filePatternLiteral ? current : "",
            separator: true,
          ),
        );
        if (context.mounted && literal != null) onChange(literal);
      },
      builder: (context, open) => AmeTooltip(
        message: "${strings.filePartsSeparator} · ${options[selected]}",
        child: TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(36, 36),
            padding: const EdgeInsets.symmetric(horizontal: 3),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: open,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (level)
                const Icon(Symbols.chevron_right_rounded, size: 20)
              else if (current == " ")
                const Icon(Symbols.space_bar_rounded, size: 18)
              else if (current.isEmpty)
                const Icon(Symbols.link_rounded, size: 18)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 68),
                  child: Text(
                    current,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              if (!level) const Icon(Symbols.arrow_drop_down_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
