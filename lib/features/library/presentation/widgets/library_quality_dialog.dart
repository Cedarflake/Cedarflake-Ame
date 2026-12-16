import "dart:async";

import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../domain/library_metadata_filter.dart";
import "../../domain/library_photo_index.dart";
import "../coordination/library_metadata_filter_summary.dart";
import "library_photo_index_controls.dart";

Future<LibraryMetadataFilter?> showLibraryQuality(
  BuildContext context,
  LibraryPhotoIndexController index, {
  LibraryMetadataFilter? filter,
}) {
  return showDialog<LibraryMetadataFilter>(
    context: context,
    builder: (_) => _QualityDialog(index, filter),
  );
}

class _QualityDialog extends StatefulWidget {
  const _QualityDialog(this.index, this.filter);
  final LibraryPhotoIndexController index;
  final LibraryMetadataFilter? filter;

  @override
  State<_QualityDialog> createState() => _QualityDialogState();
}

class _QualityDialogState extends State<_QualityDialog> {
  late LibraryQualityIssue _issue =
      widget.filter?.quality?.issue ?? LibraryQualityIssue.softFocus;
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
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final index = widget.index;
    final filter = widget.filter;
    return ListenableBuilder(
      listenable: index,
      builder: (context, _) {
        final status = index.status;
        final showChoices = _ready && filter != null && status.completed > 0;
        return AmeDialog(
          title: strings.qualityTitle,
          content: AmeDialogBody(
            error: status.stage == LibraryIndexStage.failed
                ? strings.qualityFailure
                : null,
            children: [
              if (showChoices) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final flag in LibraryQualityIssue.values)
                      ChoiceChip(
                        key: ValueKey("quality-${flag.name}"),
                        label: Text(qualityIssueLabel(strings, flag)),
                        showCheckmark: false,
                        selected: _issue == flag,
                        onSelected: (_) => setState(() => _issue = flag),
                      ),
                  ],
                ),
                if (_issue == LibraryQualityIssue.small)
                  Text(
                    strings.qualitySizeHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
              if (_ready)
                LibraryPhotoIndexControls(
                  index: index,
                  labels: (
                    id: "quality",
                    intro: strings.qualityIntro,
                    prepare: strings.qualityCheck,
                    start: strings.qualityStart,
                    resume: strings.resume,
                    stopping: strings.qualityPause,
                    clear: strings.qualityErase,
                    confirm: strings.qualityRemoval,
                    impact: strings.qualityRemovalBody,
                    progress: strings.qualityProgress,
                  ),
                  onCleared: () {
                    if (filter != null && filter.quality != null) {
                      Navigator.pop(
                        context,
                        filter.copyWith(clearQuality: true),
                      );
                    }
                  },
                )
              else
                Text(strings.qualityCheck),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.close),
            ),
            if (showChoices)
              FilledButton(
                key: const Key("quality-apply"),
                onPressed: () => Navigator.pop(
                  context,
                  filter.copyWith(
                    quality: (issue: _issue, cursor: status.cursor),
                  ),
                ),
                child: Text(strings.apply),
              ),
          ],
        );
      },
    );
  }
}
