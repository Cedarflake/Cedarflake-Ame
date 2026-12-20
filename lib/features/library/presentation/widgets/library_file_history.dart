import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../../../app/presentation/ame_tray.dart";
import "../../application/library_file_history_window.dart";
import "../../application/library_file_operations.dart";
import "../../domain/library_file_operations.dart";
import "library_file_history_tiles.dart";

Future<void> showLibraryFileHistory(BuildContext context) => showAmeTray<void>(
  context: context,
  enableDrag: true,
  builder: (_) => const LibraryFileHistory(builder: _tray),
);

Widget _tray(BuildContext context, LibraryHistoryParts parts) => SizedBox(
  width: 760,
  height: MediaQuery.sizeOf(context).height * .68,
  child: Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Flexible(
                  child: Text(
                    context.l10n.fileOperationHistory,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                parts.progress,
              ],
            ),
            parts.selector,
          ],
        ),
        Expanded(child: parts.body ?? Center(child: Text(parts.emptyMessage))),
        if (parts.recycleBin case final button?)
          Align(alignment: AlignmentDirectional.centerStart, child: button),
      ],
    ),
  ),
);

typedef LibraryHistoryParts = ({
  bool reports,
  Widget progress,
  Widget selector,
  Widget? recycleBin,
  Widget? body,
  String emptyMessage,
});

/// The workspace and the tray arrange the same commands in different places.
class LibraryFileHistory extends ConsumerStatefulWidget {
  const LibraryFileHistory({required this.builder, super.key});

  final Widget Function(BuildContext, LibraryHistoryParts) builder;

  @override
  ConsumerState<LibraryFileHistory> createState() => _FileHistoryState();
}

class _FileHistoryState extends ConsumerState<LibraryFileHistory> {
  late final LibraryFileHistoryWindow<LibraryFileRecord> _records;
  late final LibraryFileHistoryWindow<LibraryFileExport> _reports;
  bool _showReports = false;

  @override
  void initState() {
    super.initState();
    final files = ref.read(libraryFileOperationsProvider);
    _records = LibraryFileHistoryWindow<LibraryFileRecord>(
      files.history,
      (item) => item.id,
    )..open();
    _reports = LibraryFileHistoryWindow<LibraryFileExport>(
      files.exports,
      (item) => item.id,
    );
  }

  @override
  void dispose() {
    _records.dispose();
    _reports.dispose();
    super.dispose();
  }

  void _select(bool? reports) {
    if (reports == null || reports == _showReports) return;
    if (reports) _reports.open();
    setState(() => _showReports = reports);
  }

  void _fileActivity(LibraryFileActivity? previous, LibraryFileActivity next) {
    if (previous?.busy != true || next.busy) return;
    switch (next.purpose) {
      case LibraryFileActivityPurpose.action:
        _records.refresh();
        if (next.progress?.export != null) _reports.refresh();
      case LibraryFileActivityPurpose.recovery:
        _records.revalidate();
      case LibraryFileActivityPurpose.report:
        _reports.revalidate();
    }
  }

  Future<void> _openRecycleBin() async {
    try {
      await ref.read(libraryFileOperationsProvider).openRecycleBin();
    } on Object {
      if (mounted) {
        showAmeTransientFeedback(
          context,
          message: context.l10n.recycleBinOpenFailed,
          severity: AmeNotificationSeverity.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryFileActionsProvider, _fileActivity);
    final busy = ref.watch(
      libraryFileActionsProvider.select((value) => value.busy),
    );
    // Keep each viewport alive. Restoring a pixel offset alone loses the
    // visible row when older, variable-height entries have left the cache.
    return IndexedStack(
      sizing: StackFit.passthrough,
      index: _showReports ? 1 : 0,
      children: [
        _surface(
          _records,
          reports: false,
          tile: (item) => LibraryFileRecordTile(item: item, busy: busy),
        ),
        if (_reports.started)
          _surface(
            _reports,
            reports: true,
            tile: (item) => LibraryFileExportTile(item: item, busy: busy),
          ),
      ],
    );
  }

  Widget _surface<T>(
    LibraryFileHistoryWindow<T> history, {
    required bool reports,
    required Widget Function(T) tile,
  }) {
    final strings = context.l10n;
    return TickerMode(
      enabled: _showReports == reports,
      child: ListenableBuilder(
        listenable: history,
        builder: (context, _) => widget.builder(context, (
          reports: reports,
          progress: AmeLoadingProgress(
            active: history.loading && history.count > 0,
            size: 24,
            semanticsLabel: reports
                ? strings.updatingReport
                : strings.updatingFileRecords,
          ),
          selector: AmeChoice<bool>.menu(
            key: const Key("library-file-history-mode"),
            value: reports,
            entries: [
              AmeChoiceEntry(value: false, label: strings.fileRecords),
              AmeChoiceEntry(value: true, label: strings.operationReport),
            ],
            onSelected: _select,
          ),
          recycleBin: reports
              ? null
              : TextButton.icon(
                  key: const Key("library-file-history-recycle-bin"),
                  onPressed: _openRecycleBin,
                  icon: const Icon(Symbols.recycling_rounded),
                  label: Text(strings.openRecycleBin),
                ),
          emptyMessage: reports
              ? strings.noExportHistory
              : strings.noFileOperations,
          body: _body(context, history, tile, reports: reports),
        )),
      ),
    );
  }

  Widget? _body<T>(
    BuildContext context,
    LibraryFileHistoryWindow<T> history,
    Widget Function(T) tile, {
    required bool reports,
  }) {
    final strings = context.l10n;
    final failure = history.failed
        ? AmeDialogReadFailure(
            message: reports
                ? strings.reportHistoryUnavailable
                : strings.fileHistoryUnavailable,
            onRetry: history.retry,
          )
        : null;
    if (history.count == 0) {
      if (!history.loading) return failure;
      return Center(
        child: AmeLoadingProgress(
          semanticsLabel: reports
              ? strings.loadingReport
              : strings.loadingFileRecords,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: AmeScrollMotion(
            child: ListView.builder(
              key: ValueKey(history.newestId),
              itemCount: history.count,
              itemBuilder: (_, index) => Builder(
                // Track the row's lifetime. A scrollbar jump can build and
                // discard intermediate rows within a single layout pass.
                builder: (context) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (context.mounted && _showReports == reports) {
                      history.ensureItem(index);
                    }
                  });
                  final item = history.itemAt(index);
                  if (item == null) {
                    return SizedBox(
                      height: 32 + MediaQuery.textScalerOf(context).scale(56),
                    );
                  }
                  return tile(item);
                },
              ),
            ),
          ),
        ),
        ?failure,
      ],
    );
  }
}
