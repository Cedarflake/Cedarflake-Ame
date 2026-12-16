import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../application/library_photo_index_controller.dart";
import "../../domain/library_photo_index.dart";

typedef LibraryIndexLabels = ({
  String id,
  String intro,
  String prepare,
  String start,
  String resume,
  String stopping,
  String clear,
  String confirm,
  String impact,
  String Function(int, int) progress,
});

class LibraryPhotoIndexControls extends StatelessWidget {
  const LibraryPhotoIndexControls({
    required this.title,
    required this.index,
    required this.ready,
    required this.error,
    required this.children,
    required this.actions,
    required this.labels,
    this.onCleared,
    this.contentWidth = 440,
    this.hasRetainedData = false,
    super.key,
  });

  final String title;
  final double contentWidth;
  final bool hasRetainedData;
  final bool ready;
  final String? error;
  final List<Widget> children;
  final List<Widget> actions;
  final LibraryPhotoIndexController index;
  final LibraryIndexLabels labels;
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) {
    final presentation = LibraryIndexPresentation(
      index: index,
      labels: labels,
      ready: ready,
      hasRetainedData: hasRetainedData,
      onCleared: onCleared,
    );
    final controls = presentation.actions(context);
    return AmeDialog(
      title: title,
      contentWidth: contentWidth,
      content: AmeDialogBody(
        error: error,
        children: [
          ...children,
          if (ready) presentation.progress(context) else Text(labels.prepare),
        ],
      ),
      actions: controls.isEmpty
          ? actions
          : [
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                spacing: 12,
                overflowSpacing: 4,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  Wrap(spacing: 8, runSpacing: 4, children: controls),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: actions,
                  ),
                ],
              ),
            ],
    );
  }
}

class LibraryIndexPresentation {
  const LibraryIndexPresentation({
    required this.index,
    required this.labels,
    required this.ready,
    this.hasRetainedData = false,
    this.onCleared,
  });

  final LibraryPhotoIndexController index;
  final LibraryIndexLabels labels;
  final bool ready;
  final bool hasRetainedData;
  final VoidCallback? onCleared;

  Future<void> _clear(BuildContext context) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AmeDialog(
        title: labels.confirm,
        content: Text(labels.impact),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(labels.clear),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    final previous = index.erased;
    await index.disable(clear: true);
    if (context.mounted && index.erased != previous) onCleared?.call();
  }

  Widget progress(BuildContext context) {
    final strings = context.l10n;
    final p = index.status;
    final missing = !index.enabled && p.cursor == 0;
    final percent = p.packageSize == 0
        ? 0
        : (p.downloaded * 100 ~/ p.packageSize).clamp(0, 100);
    final label = switch (p.stage) {
      LibraryIndexStage.preparing => labels.prepare,
      LibraryIndexStage.downloading => strings.photoTextDownloading(percent),
      LibraryIndexStage.waiting => strings.photoTextWaiting,
      LibraryIndexStage.stopping => labels.stopping,
      LibraryIndexStage.off ||
      LibraryIndexStage.failed when missing => labels.intro,
      _ => labels.progress(p.completed, p.total),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label),
        if (p.stage == LibraryIndexStage.downloading ||
            p.stage == LibraryIndexStage.reading && p.total > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AmeLinearProgress(
              value: p.stage == LibraryIndexStage.downloading
                  ? percent / 100
                  : ((p.completed + p.skipped) / p.total).clamp(0, 1),
              semanticsLabel: label,
            ),
          ),
        if (p.skipped > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(strings.photoTextSkipped(p.skipped)),
          ),
      ],
    );
  }

  List<Widget> actions(BuildContext context) {
    final strings = context.l10n;
    final p = index.status;
    if (!ready || p.stage == LibraryIndexStage.stopping) return const [];
    final idle = p.stage == LibraryIndexStage.off;
    final failed = p.stage == LibraryIndexStage.failed;
    final missing = !index.enabled && p.cursor == 0;
    return [
      if (p.active || (p.stage == LibraryIndexStage.finished && index.enabled))
        TextButton(
          key: Key("pause-${labels.id}"),
          onPressed: () => index.disable(),
          child: Text(strings.pause),
        ),
      if (idle || failed || (!p.active && p.skipped > 0))
        FilledButton.tonal(
          key: Key("enable-${labels.id}"),
          onPressed: () => index.enable(retry: failed || p.skipped > 0),
          child: Text(
            missing
                ? labels.start
                : failed || p.skipped > 0
                ? strings.retry
                : labels.resume,
          ),
        ),
      if (p.cursor > 0 || hasRetainedData)
        TextButton(
          key: Key("erase-${labels.id}"),
          onPressed: () => _clear(context),
          child: Text(labels.clear),
        ),
    ];
  }
}
