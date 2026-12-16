import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_date_picker_calendar.dart";
import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_controller.dart";
import "../../domain/library_file_operations.dart";
import "../coordination/library_metadata_edit_draft.dart";
import "../coordination/library_metadata_filter_draft.dart";

class LibraryMetadataEditor extends ConsumerStatefulWidget {
  const LibraryMetadataEditor({
    required this.selection,
    required this.destination,
    required this.onChanged,
    super.key,
  });

  final LibraryFileSelection selection;
  final Widget destination;
  final ValueChanged<LibraryMetadataEdit?> onChanged;

  @override
  ConsumerState<LibraryMetadataEditor> createState() =>
      _LibraryMetadataEditorState();
}

class _LibraryMetadataEditorState extends ConsumerState<LibraryMetadataEditor> {
  late final _draft = LibraryMetadataEditDraft(
    asset: selectedMetadataSource(
      widget.selection,
      ref.read(libraryControllerProvider).assets,
    ),
  );
  late final _controllers = {
    for (final input in MetadataInput.values)
      input: TextEditingController(text: _draft.text(input)),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback update) {
    setState(update);
    widget.onChanged(_draft.edit);
  }

  Future<void> _calendar() async {
    final selected = await showAmeDatePicker(
      context: context,
      helpText: context.l10n.captureDate,
      initialDate:
          parseLibraryFilterDate(_draft.text(MetadataInput.date)) ??
          DateTime.now(),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted || selected == null) return;
    final text = formatLibraryFilterDate(selected);
    _controllers[MetadataInput.date]!.text = text;
    _change(() => _draft.fields[MetadataInput.date] = text);
  }

  Widget _field(
    MetadataInput input,
    String label, {
    String? hint,
    Widget? suffix,
  }) {
    final strings = context.l10n;
    final duration = const {
      MetadataInput.days,
      MetadataInput.hours,
      MetadataInput.minutes,
    }.contains(input);
    final invalid = _draft.text(input).isNotEmpty && !_draft.valid(input);
    return TextField(
      key: ValueKey("metadata-${input.name}"),
      controller: _controllers[input],
      keyboardType: duration ? TextInputType.number : TextInputType.text,
      onChanged: (value) => _change(() => _draft.fields[input] = value),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        hintText: hint,
        suffixIcon: suffix,
        errorMaxLines: 3,
        errorText: !invalid || duration
            ? null
            : switch (input) {
                MetadataInput.date => strings.invalidDate,
                MetadataInput.clock => strings.metadataInvalidTime,
                _ => strings.metadataTextInvalid,
              },
      ),
    );
  }

  Widget _row(List<Widget> fields) {
    final media = MediaQuery.of(context);
    if (media.textScaler.scale(14) > 19 || media.size.width < 535) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: fields,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [for (final field in fields) Expanded(child: field)],
    );
  }

  Widget? _timing(TextStyle? note) {
    final strings = context.l10n;
    switch (_draft.change) {
      case CaptureChange.keep:
        return null;
      case CaptureChange.set:
        return _row([
          _field(
            MetadataInput.date,
            strings.date,
            hint: "YYYY-MM-DD",
            suffix: IconButton(
              tooltip: strings.captureDate,
              icon: const Icon(Symbols.calendar_today_rounded, size: 20),
              onPressed: _calendar,
            ),
          ),
          _field(MetadataInput.clock, strings.metadataTime, hint: "HH:mm:ss"),
        ]);
      case CaptureChange.earlier || CaptureChange.later:
        final invalid =
            [
              MetadataInput.days,
              MetadataInput.hours,
              MetadataInput.minutes,
            ].any((key) => _draft.text(key).isNotEmpty) &&
            _draft.shift == null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            _row([
              _field(MetadataInput.days, strings.metadataDayCount, hint: "0"),
              _field(MetadataInput.hours, strings.metadataHourCount, hint: "0"),
              _field(
                MetadataInput.minutes,
                strings.metadataMinuteCount,
                hint: "0",
              ),
            ]),
            Text(
              invalid
                  ? strings.metadataInvalidShift
                  : strings.metadataShiftHint,
              style: invalid
                  ? note?.copyWith(color: Theme.of(context).colorScheme.error)
                  : note,
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    const tabShape = BorderRadius.vertical(top: Radius.circular(12));
    final note = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DefaultTabController(
          length: 2,
          child: TabBar(
            indicatorSize: TabBarIndicatorSize.label,
            splashBorderRadius: tabShape,
            tabs: [
              Tab(text: strings.metadataFields),
              Tab(text: strings.metadataPrivate),
            ],
            onTap: (index) {
              if (_draft.removePrivate != (index == 1)) {
                _change(() => _draft.removePrivate = index == 1);
              }
            },
          ),
        ),
        AmeDisclosure(
          child: _draft.removePrivate
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    AmeChoice<CaptureChange>(
                      width: 440,
                      label: strings.timeTaken,
                      value: _draft.change,
                      entries: [
                        AmeChoiceEntry(
                          value: CaptureChange.keep,
                          label: strings.metadataKeepTime,
                        ),
                        AmeChoiceEntry(
                          value: CaptureChange.set,
                          label: strings.metadataSetTime,
                        ),
                        AmeChoiceEntry(
                          value: CaptureChange.earlier,
                          label: strings.metadataEarlier,
                        ),
                        AmeChoiceEntry(
                          value: CaptureChange.later,
                          label: strings.metadataLater,
                        ),
                      ],
                      onSelected: (value) {
                        if (value != null) {
                          _change(() => _draft.change = value);
                        }
                      },
                    ),
                    AmeDisclosure(
                      child: switch (_timing(note)) {
                        final timing? => Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: timing,
                        ),
                        null => null,
                      },
                    ),
                    const SizedBox(height: 16),
                    _row([
                      _field(
                        MetadataInput.make,
                        strings.cameraMake,
                        hint: _draft.camera?.make,
                      ),
                      _field(
                        MetadataInput.model,
                        strings.cameraModel,
                        hint: _draft.camera?.model,
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _field(MetadataInput.artist, strings.metadataArtist),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        widget.destination,
        const SizedBox(height: 8),
        Text(
          _draft.removePrivate
              ? strings.metadataScrubHelp
              : strings.metadataCopyHelp,
          style: note,
        ),
        const SizedBox(height: 4),
        Text(strings.metadataCopyFormats, style: note),
      ],
    );
  }
}
