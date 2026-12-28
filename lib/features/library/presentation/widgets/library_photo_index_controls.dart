import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../application/library_photo_index_controller.dart";
import "../../domain/library_photo_index.dart";
import "../coordination/library_photo_download.dart";

typedef LibraryIndexLabels = ({
  String id,
  String intro,
  String prepare,
  String start,
  IconData startIcon,
  String stopping,
  String Function(int, int) progress,
});

LibraryIndexLabels qualityLabels(AppLocalizations strings) => (
  id: "quality",
  intro: strings.qualityIntro,
  prepare: strings.qualityCheck,
  start: strings.qualityStart,
  startIcon: Symbols.center_focus_strong_rounded,
  stopping: strings.qualityPause,
  progress: strings.qualityProgress,
);

class LibraryPhotoIndexControls extends StatelessWidget {
  const LibraryPhotoIndexControls({
    required this.title,
    required this.index,
    required this.ready,
    required this.error,
    required this.children,
    required this.emptyMessage,
    this.submit,
    this.reading = false,
    required this.labels,
    this.contentWidth = 440,
    this.hasRetainedData = false,
    super.key,
  });

  final String title;
  final double contentWidth;
  final bool hasRetainedData;
  final bool ready;
  final bool reading;
  final String? error;
  final List<Widget> children;
  final String emptyMessage;
  final Widget? submit;
  final LibraryPhotoIndexController index;
  final LibraryIndexLabels labels;

  @override
  Widget build(BuildContext context) {
    final presentation = LibraryIndexPresentation(
      index: index,
      labels: labels,
      ready: ready,
      hasRetainedData: hasRetainedData,
    );
    final controls = presentation.actions(context);
    return AmeDialog(
      title: title,
      isLoading: error == null && children.isEmpty && (!ready || reading),
      loadingLabel: labels.prepare,
      contentWidth: contentWidth,
      content: AmeDialogBody(
        error: error,
        children: [
          ...children,
          if (ready && error == null && presentation.showProgress)
            presentation.progress(context)
          else if (ready && !reading && error == null && children.isEmpty)
            Text(
              index.status.skipped > 0
                  ? context.l10n.photoTextSkipped(index.status.skipped)
                  : emptyMessage,
            ),
        ],
      ),
      actions: [
        if (submit != null) ...controls,
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.close),
        ),
        if (submit case final button?) button else ...controls,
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
  });

  final LibraryPhotoIndexController index;
  final LibraryIndexLabels labels;
  final bool ready;
  final bool hasRetainedData;

  bool get showProgress =>
      index.status.cursor == 0 &&
      !hasRetainedData &&
      index.status.stage != LibraryIndexStage.finished;

  Widget? messageActions(
    BuildContext context, {
    required bool reading,
    required bool showStatus,
    required List<Widget> actions,
  }) {
    final loading = !ready || reading;
    if (!loading && !showStatus && actions.isEmpty) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (loading)
          AmeLoadingProgress(semanticsLabel: labels.prepare)
        else if (showStatus)
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: progress(context),
          ),
        if (actions.isNotEmpty)
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: actions),
      ],
    );
  }

  Widget progress(BuildContext context) {
    final strings = context.l10n;
    final p = index.status;
    final missing = !index.enabled && p.cursor == 0;
    final percent = p.packageSize == 0
        ? 0
        : (p.downloaded * 100 ~/ p.packageSize).clamp(0, 100);
    final label = switch (p.stage) {
      LibraryIndexStage.off when index.enabled => labels.prepare,
      LibraryIndexStage.preparing => labels.prepare,
      LibraryIndexStage.downloading => strings.modelDownloadPercent(percent),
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
      if (idle && missing && !hasRetainedData)
        FilledButton.icon(
          key: Key("enable-${labels.id}"),
          onPressed: () => requestPhotoIndex(context, index),
          icon: Icon(labels.startIcon),
          label: Text(labels.start),
        ),
      if (failed)
        FilledButton.icon(
          key: Key("retry-${labels.id}"),
          onPressed: () => requestPhotoIndex(context, index, retry: true),
          icon: const Icon(Symbols.refresh_rounded),
          label: Text(strings.retry),
        ),
    ];
  }
}
