import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../coordination/library_file_pattern.dart";
import "library_file_pattern_menu.dart";

class LibraryFilePatternComposer extends StatelessWidget {
  const LibraryFilePatternComposer({
    required this.draft,
    required this.rename,
    required this.onChange,
    required this.edit,
    super.key,
  });
  final Widget edit;
  final LibraryFilePattern draft;
  final bool rename;
  final ValueChanged<LibraryFilePattern> onChange;

  Future<void> _choose(BuildContext context, String value, {int? index}) async {
    final current = index == null ? "" : draft.fields[index];
    switch (value) {
      case "earlier":
        onChange(draft.move(index!, index - 1));
        return;
      case "later":
        onChange(draft.move(index!, index + 1));
        return;
      case "remove":
        onChange(draft.remove(index!));
        return;
      case "digits":
        final digits = await _digits(context, current.length - 2);
        if (digits != null && context.mounted) {
          onChange(draft.replace(index!, "[${'N' * digits}]"));
        }
        return;
      case filePatternLiteral:
        final literal = await showDialog<String>(
          context: context,
          builder: (_) => FilePatternLiteralDialog(
            initial: LibraryFilePattern.validLiteral(current) ? current : "",
            separator: false,
          ),
        );
        if (literal == null || !context.mounted) return;
        value = literal;
    }
    onChange(
      index == null
          ? draft.append(value, rename: rename)
          : draft.replace(index, value),
    );
  }

  Future<int?> _digits(BuildContext context, int digits) => showDialog<int>(
    context: context,
    builder: (context) => AmeDialog(
      title: context.l10n.filePartsNumber,
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 1; i <= 8; i++)
            ChoiceChip(
              label: Text("1".padLeft(i, "0")),
              selected: digits == i,
              showCheckmark: false,
              onSelected: (_) => Navigator.pop(context, i),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
      ],
    ),
  );

  Widget _field(BuildContext context, int i) {
    final strings = context.l10n;
    final item = draft.fields[i];
    final fields = patternFields(strings);
    final number = LibraryFilePattern.number.hasMatch(item);
    final literal = LibraryFilePattern.validLiteral(item);
    final label = switch (item) {
      "[abc]" => "a, b, c",
      "[ABC]" => "A, B, C",
      "" => strings.filePartsEmpty,
      _ when number => strings.fileTemplateCounter,
      _ when literal => item,
      _ => fields[item]?.label ?? item,
    };
    final controls = <String, PatternOption>{
      if (literal)
        filePatternLiteral: (
          label: strings.filePartsTextEdit,
          icon: Symbols.edit_rounded,
        ),
      if (number)
        "digits": (
          label: strings.filePartsNumber,
          icon: Symbols.numbers_rounded,
        ),
      if (i > 0)
        "earlier": (
          label: strings.filePartsBefore,
          icon: Symbols.arrow_back_rounded,
        ),
      if (i < draft.fields.length - 1)
        "later": (
          label: strings.filePartsAfter,
          icon: Symbols.arrow_forward_rounded,
        ),
      "remove": (label: strings.filePartsRemove, icon: Symbols.close_rounded),
    };
    fields.remove(item);
    if (number) fields.remove(LibraryFilePattern.sequence);
    if (literal) fields.remove(filePatternLiteral);
    final colors = Theme.of(context).colorScheme;
    Widget chip(VoidCallback? open, {bool drop = false}) => InputChip(
      key: open == null ? null : ValueKey("file-field-$i"),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 156),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      side: BorderSide.none,
      backgroundColor: drop
          ? colors.primaryContainer
          : colors.surfaceContainerHighest,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onPressed: open,
      onDeleted: open == null ? null : () => onChange(draft.remove(i)),
      deleteButtonTooltipMessage: strings.filePartsRemove,
      deleteIcon: const Icon(Symbols.close_rounded, size: 15),
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != i,
      onAcceptWithDetails: (details) => onChange(draft.move(details.data, i)),
      builder: (context, candidates, _) => Draggable<int>(
        data: i,
        feedback: Material(
          type: MaterialType.transparency,
          child: Chip(label: Text(label)),
        ),
        childWhenDragging: Opacity(opacity: 0.45, child: chip(() {})),
        child: FilePatternMenu(
          options: {...controls, ...fields},
          dividerAt: controls.length,
          onSelected: (v) => _choose(context, v, index: i),
          builder: (_, open) => chip(open, drop: candidates.isNotEmpty),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              rename ? strings.fileTemplateName : strings.fileTemplatePath,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LibraryFilePatternPresets(rename: rename, onChange: onChange),
                FilePatternMenu(
                  options: patternFields(strings),
                  onSelected: (v) => _choose(context, v),
                  builder: (context, open) => TextButton.icon(
                    key: const Key("file-add-field"),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: open,
                    icon: const Icon(Symbols.add_rounded, size: 18),
                    label: Text(strings.filePartsAdd),
                  ),
                ),
                edit,
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          runSpacing: 8,
          children: [
            for (final (i, _) in draft.fields.indexed)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                children: [
                  if (i > 0)
                    FilePatternJoin(
                      key: ValueKey("file-join-$i"),
                      current: draft.separators[i - 1],
                      allowLevel: !rename && draft.depth < 8,
                      onChange: (value) =>
                          onChange(draft.connect(i - 1, value)),
                    ),
                  _field(context, i),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          switch (rename) {
            _ when draft.fields.isEmpty => strings.filePartsEmpty,
            false when draft.depth >= 8 => strings.filePartsDepth,
            true => strings.filePartsHint,
            false => strings.filePartsLevelHint,
          },
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class LibraryFilePatternPresets extends StatelessWidget {
  const LibraryFilePatternPresets({
    required this.rename,
    required this.onChange,
    super.key,
  });
  final bool rename;
  final ValueChanged<LibraryFilePattern> onChange;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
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
    return AmePopupMenuButton<String>(
      labels: entries.values,
      hasContentIcon: false,
      items: [
        for (final entry in entries.entries)
          PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onSelected: (value) => onChange(LibraryFilePattern.parse(value)),
      builder: (_, open) => TextButton.icon(
        onPressed: open,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        iconAlignment: IconAlignment.end,
        icon: const Icon(Symbols.arrow_drop_down_rounded, size: 18),
        label: Text(strings.filePartsPresets),
      ),
    );
  }
}
