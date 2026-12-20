import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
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
        OverflowBar(
          alignment: parts.reports
              ? MainAxisAlignment.end
              : MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          overflowSpacing: 4,
          children: [
            ?parts.recycleBin,
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: parts.navigation,
            ),
          ],
        ),
      ],
    ),
  ),
);

typedef LibraryHistoryParts = ({
  bool reports,
  Widget progress,
  Widget selector,
  Widget? recycleBin,
  List<Widget> navigation,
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
  final _scrollPositions =
      <bool, ({BigInt? before, PageStorageBucket bucket})>{};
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
        _records.refresh(latest: !_records.loading);
        if (next.progress?.export != null) _reports.refresh();
      case LibraryFileActivityPurpose.recovery:
        _records.refresh();
      case LibraryFileActivityPurpose.report:
        _reports.refresh();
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
    final page = _showReports ? _reports : _records;
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: page,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final hasRows = page.items.isNotEmpty;
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final compact = constraints.maxWidth < 560 * scale;
          return widget.builder(context, (
            reports: _showReports,
            progress: AmeLoadingProgress(
              active: page.loading && hasRows,
              size: 24,
              semanticsLabel: _showReports
                  ? strings.updatingReport
                  : strings.updatingFileRecords,
            ),
            selector: AmeChoice<bool>.menu(
              key: const Key("library-file-history-mode"),
              value: _showReports,
              entries: [
                AmeChoiceEntry(value: false, label: strings.fileRecords),
                AmeChoiceEntry(value: true, label: strings.operationReport),
              ],
              onSelected: _select,
            ),
            recycleBin: _showReports
                ? null
                : TextButton.icon(
                    key: const Key("library-file-history-recycle-bin"),
                    onPressed: _openRecycleBin,
                    icon: const Icon(Symbols.recycling_rounded),
                    label: Text(strings.openRecycleBin),
                  ),
            navigation: [
              _pageButton(
                key: const Key("library-file-history-latest"),
                onPressed: page.canGoLatest ? page.latest : null,
                label: strings.latestRecords,
                icon: Symbols.first_page_rounded,
                compact: compact,
              ),
              _pageButton(
                key: const Key("library-file-history-earlier"),
                onPressed: page.canGoEarlier ? page.earlier : null,
                label: strings.earlierRecords,
                icon: Symbols.chevron_right_rounded,
                compact: compact,
              ),
            ],
            emptyMessage: _showReports
                ? strings.noExportHistory
                : strings.noFileOperations,
            body: _showReports
                ? _body(
                    context,
                    _reports,
                    (item) => LibraryFileExportTile(item: item, busy: busy),
                  )
                : _body(
                    context,
                    _records,
                    (item) => LibraryFileRecordTile(item: item, busy: busy),
                  ),
          ));
        },
      ),
    );
  }

  Widget _pageButton({
    required Key key,
    required VoidCallback? onPressed,
    required String label,
    required IconData icon,
    required bool compact,
  }) => compact
      ? AmeTooltip(
          message: label,
          child: IconButton(
            key: key,
            onPressed: onPressed,
            icon: Icon(icon, semanticLabel: label),
          ),
        )
      : TextButton(key: key, onPressed: onPressed, child: Text(label));

  // Switching lists restores the current page. Paging starts at the first row.
  PageStorageBucket _scrollBucket(BigInt? before) {
    final saved = _scrollPositions[_showReports];
    if (saved != null && saved.before == before) return saved.bucket;
    final bucket = PageStorageBucket();
    _scrollPositions[_showReports] = (before: before, bucket: bucket);
    return bucket;
  }

  Widget? _body<T>(
    BuildContext context,
    LibraryFileHistoryWindow<T> page,
    Widget Function(T) tile,
  ) {
    final strings = context.l10n;
    final failure = page.failed
        ? AmeDialogReadFailure(
            message: _showReports
                ? strings.reportHistoryUnavailable
                : strings.fileHistoryUnavailable,
            onRetry: page.retry,
          )
        : null;
    if (page.items.isEmpty) {
      if (!page.loading) return failure;
      return Center(
        child: AmeLoadingProgress(
          semanticsLabel: _showReports
              ? strings.loadingReport
              : strings.loadingFileRecords,
        ),
      );
    }
    final rows = page.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PageStorage(
            bucket: _scrollBucket(page.before),
            child: AmeScrollMotion(
              child: ListView.builder(
                key: PageStorageKey((_showReports, page.before)),
                itemCount: rows.length,
                itemBuilder: (context, index) => tile(rows[index]),
              ),
            ),
          ),
        ),
        ?failure,
      ],
    );
  }
}
