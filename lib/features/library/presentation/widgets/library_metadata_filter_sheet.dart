import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_date_picker_calendar.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_tray.dart";
import "../../domain/library_metadata_filter.dart";
import "../coordination/library_metadata_filter_draft.dart";
import "../library_filter_strings.dart";
import "library_filter_format_choices.dart";
import "library_filter_range_fields.dart";

Future<LibraryMetadataFilter?> showLibraryMetadataFilterSheet(
  BuildContext context,
  LibraryMetadataFilter filter,
) => showAmeTray<LibraryMetadataFilter>(
  context: context,
  builder: (_) => LibraryMetadataFilterSheet(filter: filter),
);

class LibraryMetadataFilterSheet extends StatefulWidget {
  const LibraryMetadataFilterSheet({required this.filter, super.key});
  final LibraryMetadataFilter filter;

  @override
  State<LibraryMetadataFilterSheet> createState() =>
      _LibraryMetadataFilterSheetState();
}

class _LibraryMetadataFilterSheetState
    extends State<LibraryMetadataFilterSheet> {
  final _form = GlobalKey<FormState>();
  late final _initial = LibraryMetadataFilterDraft.fromFilter(widget.filter);
  late final _fields = {
    for (final field in LibraryFilterField.values)
      if (field != LibraryFilterField.extension)
        field: TextEditingController(text: _initial.values[field]),
  };
  late final _formats = widget.filter.extensions.toSet();
  late var _sizeUnit = _initial.sizeUnit;
  late var _dateField = _initial.dateField;
  Map<LibraryFilterField, String> _errors = {};

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() => _errors = {});

  void _apply() {
    final result = LibraryMetadataFilterDraft(
      values: {
        for (final entry in _fields.entries) entry.key: entry.value.text,
        LibraryFilterField.extension: _formats.join(","),
      },
      sizeUnit: _sizeUnit,
      dateField: _dateField,
    ).parse(context.l10n);
    if (result.filter case final filter?) {
      Navigator.of(context).pop(
        filter.copyWith(
          quality: widget.filter.quality,
          imageText: widget.filter.imageText,
          imageTextCursor: widget.filter.imageTextCursor,
        ),
      );
      return;
    }
    setState(() => _errors = result.errors);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final invalid = _form.currentState?.validateGranularly();
      if (invalid != null && invalid.isNotEmpty) {
        unawaited(Scrollable.ensureVisible(invalid.first.context));
      }
    });
  }

  Future<void> _pickDate(LibraryFilterField field, String label) async {
    final controller = _fields[field]!;
    final date = await showAmeDatePicker(
      context: context,
      helpText: label,
      initialDate:
          parseLibraryFilterDate(controller.text.trim()) ?? DateTime.now(),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && date != null) {
      setState(() {
        controller.text = formatLibraryFilterDate(date);
        _errors = {};
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.filterPhotos,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Symbols.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: AmeScrollMotion(
                child: ScrollbarTheme(
                  data: ScrollbarTheme.of(context).copyWith(
                    thumbVisibility: const WidgetStatePropertyAll(true),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(end: 24),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _section(
                            context.l10n.fileFormat,
                            LibraryFilterFormatChoices(
                              selected: _formats,
                              onToggled: (value) => setState(() {
                                if (!_formats.remove(value)) {
                                  _formats.add(value);
                                }
                                _errors = {};
                              }),
                            ),
                          ),
                          const SizedBox(height: 20),
                          _section(context.l10n.date, _dates()),
                          const SizedBox(height: 20),
                          _section(
                            context.l10n.dimensions,
                            Column(
                              children: [
                                _range(
                                  LibraryFilterField.minimumWidth,
                                  LibraryFilterField.maximumWidth,
                                  context.l10n.minimumWidth,
                                  context.l10n.maximumWidth,
                                ),
                                const SizedBox(height: 16),
                                _range(
                                  LibraryFilterField.minimumHeight,
                                  LibraryFilterField.maximumHeight,
                                  context.l10n.minimumHeight,
                                  context.l10n.maximumHeight,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          _section(
                            context.l10n.fileSize,
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _range(
                                    LibraryFilterField.minimumBytes,
                                    LibraryFilterField.maximumBytes,
                                    context.l10n.minimum,
                                    context.l10n.maximum,
                                    unit: _sizeUnit.label,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                AmeChoice<LibraryFilterSizeUnit>(
                                  width: 112,
                                  label: context.l10n.unit,
                                  value: _sizeUnit,
                                  entries: [
                                    for (final unit
                                        in LibraryFilterSizeUnit.values)
                                      AmeChoiceEntry(
                                        value: unit,
                                        label: unit.label,
                                      ),
                                  ],
                                  onSelected: (value) {
                                    if (value != null) {
                                      setState(() {
                                        _sizeUnit = value;
                                        _errors = {};
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          _section(
                            context.l10n.cameraInformation,
                            TextFormField(
                              key: const ValueKey("library-filter-camera"),
                              controller: _fields[LibraryFilterField.camera],
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                hintText: context.l10n.cameraHint,
                                border: OutlineInputBorder(),
                              ),
                              validator: (_) =>
                                  _errors[LibraryFilterField.camera],
                              errorBuilder: (context, error) => Text(error),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(const LibraryMetadataFilter()),
                  child: Text(context.l10n.clearFilters),
                ),
                OverflowBar(
                  spacing: 8,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(context.l10n.cancel),
                    ),
                    FilledButton(
                      onPressed: _apply,
                      child: Text(context.l10n.apply),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  Widget _section(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 12),
      child,
    ],
  );

  Widget _range(
    LibraryFilterField minimum,
    LibraryFilterField maximum,
    String minimumLabel,
    String maximumLabel, {
    String unit = "px",
  }) => LibraryFilterRangeFields(
    minimum: minimum,
    maximum: maximum,
    minimumLabel: minimumLabel,
    maximumLabel: maximumLabel,
    controllers: _fields,
    errors: _errors,
    onChanged: _changed,
    unit: unit,
  );

  Widget _dates() => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmeChoice<LibraryDateField>(
          width: constraints.maxWidth,
          value: _dateField,
          entries: [
            for (final field in LibraryDateField.values)
              AmeChoiceEntry(
                value: field,
                label: LibraryFilterStrings.dateFieldName(context.l10n, field),
              ),
          ],
          onSelected: (value) {
            if (value != null) setState(() => _dateField = value);
          },
        ),
        const SizedBox(height: 12),
        _date(LibraryFilterField.dateStart, context.l10n.startDate),
        const SizedBox(height: 12),
        _date(LibraryFilterField.dateEnd, context.l10n.endDate),
      ],
    ),
  );
  Widget _date(LibraryFilterField field, String label) {
    final controller = _fields[field]!;
    return TextFormField(
      key: ValueKey("library-filter-${field.name}"),
      controller: controller,
      readOnly: true,
      onTap: () => _pickDate(field, label),
      validator: (_) => _errors[field],
      errorBuilder: (context, error) => Text(error),
      decoration: InputDecoration(
        hintText: label,
        border: const OutlineInputBorder(),
        suffixIcon: controller.text.isEmpty
            ? IconButton(
                tooltip: label,
                icon: const Icon(Symbols.calendar_month_rounded),
                onPressed: () => _pickDate(field, label),
              )
            : IconButton(
                tooltip: context.l10n.clearFilter(label),
                icon: const Icon(Symbols.close_rounded),
                onPressed: () => setState(() {
                  controller.clear();
                  _errors = {};
                }),
              ),
      ),
    );
  }
}
