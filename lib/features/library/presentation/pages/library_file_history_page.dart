import "dart:async";

import "package:flutter/semantics.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_dialog_diagnostic.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../application/library_file_operations.dart";
import "../../domain/library_file_operations.dart";
import "../library_file_strings.dart";
import "../widgets/library_file_action_dialog.dart";
import "../widgets/library_file_export_list.dart";
import "../widgets/library_gallery_message.dart";
import "../widgets/library_path_text.dart";
import "../widgets/library_sidebar_content.dart";

class LibraryFileHistoryPage extends ConsumerStatefulWidget {
  const LibraryFileHistoryPage({super.key});
  @override
  ConsumerState<LibraryFileHistoryPage> createState() =>
      _LibraryFileHistoryPageState();
}

class _LibraryFileHistoryPageState
    extends ConsumerState<LibraryFileHistoryPage> {
  List<LibraryFileRecord> _items = const [];
  BigInt? _before;
  bool _loading = true;
  ({String message, BigInt? before})? _error;
  bool _showExports = false;
  List<LibraryFileExport> _exports = const [];
  BigInt? _exportBefore;
  bool _exportLoading = false;
  ({String message, BigInt? before})? _exportError;
  bool _exportsLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load([BigInt? before]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(libraryFileOperationsProvider)
          .history(before: before);
      if (mounted) {
        setState(() {
          _items = items;
          _before = before;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _error = (
            message: context.l10n.fileHistoryUnavailable,
            before: before,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadExports([BigInt? before]) async {
    setState(() {
      _exportLoading = true;
      _exportError = null;
      _exportsLoaded = true;
    });
    try {
      final items = await ref
          .read(libraryFileOperationsProvider)
          .exports(before: before);
      if (mounted) {
        setState(() {
          _exports = items;
          _exportBefore = before;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _exportError = (
            message: context.l10n.reportHistoryUnavailable,
            before: before,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _exportLoading = false);
    }
  }

  Future<void> _writeExport(LibraryFileExport item) async {
    await ref
        .read(libraryFileActionsProvider.notifier)
        .writeReport(item.batchId);
    if (mounted) await _loadExports(_exportBefore);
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

  void _selectMode(bool showExports) {
    if (showExports == _showExports) return;
    setState(() => _showExports = showExports);
    if (showExports && !_exportsLoaded) unawaited(_loadExports());
  }

  Future<void> _recover(
    LibraryFileRecord item, {
    bool continueMove = false,
  }) async {
    if (continueMove) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AmeDialog(
          title: context.l10n.confirmContinueMove,
          content: AmeDialogItem(
            icon: Symbols.drive_file_move_rounded,
            title: item.source.split(RegExp(r"[\\/]")).last,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.continueMove),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    await ref.read(libraryFileActionsProvider.notifier).recover([
      item.id,
    ], continueMove: continueMove);
    if (mounted) await _load(_before);
  }

  Future<void> _retry(LibraryFileRecord item) async {
    final submitted = await showLibraryFileAction(
      context: context,
      ref: ref,
      selection: LibraryFilesAtLocations([item.target]),
      action: item.action == LibraryFileAction.deletePermanently
          ? LibraryFileAction.recycle
          : item.action,
      initialName: item.source.split(RegExp(r"[\\/]")).last,
    );
    if (submitted == null) return;
    await submitted.completion;
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final readError = _error;
    final reportError = _exportError;
    final failedBefore = reportError?.before;
    final busy = ref.watch(libraryFileActionsProvider).busy;
    final recordsEmpty =
        !_showExports && !_loading && _error == null && _items.isEmpty;
    final exportsEmpty =
        _showExports &&
        _exportsLoaded &&
        !_exportLoading &&
        _exportError == null &&
        _exports.isEmpty;
    final showEmpty = recordsEmpty || exportsEmpty;
    final updating = _showExports
        ? _exportLoading && _exports.isNotEmpty
        : _loading && _items.isNotEmpty;
    final actions = _showExports
        ? [
            TextButton(
              key: const Key("library-file-history-latest"),
              onPressed: _exportLoading || _exportBefore == null
                  ? null
                  : () => _loadExports(),
              child: Text(context.l10n.latestRecords),
            ),
            TextButton(
              key: const Key("library-file-history-earlier"),
              onPressed: _exportLoading || _exports.length < 40
                  ? null
                  : () => _loadExports(_exports.last.id),
              child: Text(context.l10n.earlierRecords),
            ),
          ]
        : [
            TextButton.icon(
              key: const Key("library-file-history-recycle-bin"),
              onPressed: _openRecycleBin,
              icon: const Icon(Symbols.recycling_rounded),
              label: Text(context.l10n.openRecycleBin),
            ),
            TextButton(
              key: const Key("library-file-history-latest"),
              onPressed: _loading || _before == null ? null : () => _load(),
              child: Text(context.l10n.latestRecords),
            ),
            TextButton(
              key: const Key("library-file-history-earlier"),
              onPressed: _loading || _items.length < 40
                  ? null
                  : () => _load(_items.last.id),
              child: Text(context.l10n.earlierRecords),
            ),
          ];
    return Stack(
      key: const Key("library-file-history-page"),
      fit: StackFit.expand,
      children: [
        if (showEmpty)
          Positioned.fill(
            child: Semantics(
              sortKey: const OrdinalSortKey(1),
              child: LibrarySidebarContent(
                alignment: Alignment.topCenter,
                child: _showExports
                    ? LibraryGalleryMessage(
                        key: const Key("library-file-export-empty"),
                        icon: Symbols.description_rounded,
                        title: context.l10n.noExportHistory,
                      )
                    : LibraryGalleryMessage(
                        key: const Key("library-file-history-empty"),
                        icon: Symbols.history_rounded,
                        title: context.l10n.noFileOperations,
                      ),
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              sortKey: const OrdinalSortKey(0),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 12),
                child: OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 16,
                  overflowSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.l10n.fileOperationHistory,
                          key: const Key("library-file-history-title"),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: ameFontWeightRegular),
                        ),
                        const SizedBox(width: 12),
                        AmeLoadingProgress(
                          active: updating,
                          size: 24,
                          semanticsLabel: _showExports
                              ? context.l10n.updatingReport
                              : context.l10n.updatingFileRecords,
                        ),
                      ],
                    ),
                    Wrap(
                      key: const Key("library-file-history-actions"),
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        ...actions,
                        AmeChoice<bool>.menu(
                          key: const Key("library-file-history-mode"),
                          value: _showExports,
                          entries: [
                            AmeChoiceEntry(
                              value: false,
                              label: context.l10n.fileRecords,
                            ),
                            AmeChoiceEntry(
                              value: true,
                              label: context.l10n.operationReport,
                            ),
                          ],
                          onSelected: (value) {
                            if (value != null) _selectMode(value);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: AmeLoadingContent(
                        isLoading: _showExports
                            ? _exportLoading && _exports.isEmpty
                            : _loading && _items.isEmpty,
                        semanticsLabel: _showExports
                            ? context.l10n.loadingReport
                            : context.l10n.loadingFileRecords,
                        child: showEmpty
                            ? const SizedBox.shrink()
                            : switch ((
                                _showExports,
                                _items.isEmpty && !_loading,
                              )) {
                                (true, _) => LibraryFileExportList(
                                  items: _exports,
                                  loading: _exportLoading,
                                  error: reportError?.message,
                                  onRetry: () => _loadExports(failedBefore),
                                  onWrite: (item) =>
                                      unawaited(_writeExport(item)),
                                ),
                                (false, true) when readError != null =>
                                  AmeDialogReadFailure(
                                    message: readError.message,
                                    onRetry: () => _load(readError.before),
                                  ),
                                (false, true) => const SizedBox.shrink(),
                                (false, false) => AmeScrollMotion(
                                  child: ListView.builder(
                                    itemCount: _items.length,
                                    itemBuilder: (context, index) {
                                      final item = _items[index];
                                      final status = item.failure == null
                                          ? LibraryFileStrings.phase(
                                              context.l10n,
                                              item.phase,
                                            )
                                          : LibraryFileStrings.failure(
                                              context.l10n,
                                              item.failure,
                                              action: item.action,
                                            );
                                      return ListTile(
                                        onTap: item.detail == null
                                            ? null
                                            : () => showDialog<void>(
                                                context: context,
                                                builder: (context) => AmeDialog(
                                                  title: context
                                                      .l10n
                                                      .fileOperationDetails,
                                                  content: AmeDialogDiagnostic(
                                                    detail: item.detail!,
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            context,
                                                          ),
                                                      child: Text(
                                                        context
                                                            .l10n
                                                            .acknowledge,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 6,
                                            ),
                                        leading: const Icon(
                                          Symbols.draft_rounded,
                                        ),
                                        title: Text(
                                          "${LibraryFileStrings.action(context.l10n, item.action)} · ${item.source.split(RegExp(r"[\\/]")).last}",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(status),
                                            Text(
                                              displayLibraryPath(
                                                item.destination ?? item.source,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (item.canRetry)
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _retry(item),
                                                child: Text(context.l10n.retry),
                                              ),
                                            if (item.canContinueMove)
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _recover(
                                                        item,
                                                        continueMove: true,
                                                      ),
                                                child: Text(
                                                  context.l10n.continueMove,
                                                ),
                                              )
                                            else if ({
                                              LibraryFileRecordPhase.prepared,
                                              LibraryFileRecordPhase
                                                  .nameOccupied,
                                              LibraryFileRecordPhase.executing,
                                              LibraryFileRecordPhase
                                                  .removingSource,
                                              LibraryFileRecordPhase
                                                  .nativeCompleted,
                                              LibraryFileRecordPhase.uncertain,
                                            }.contains(item.phase))
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => _recover(item),
                                                child: Text(
                                                  context.l10n.checkResults,
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              },
                      ),
                    ),
                    if (_error case final error?
                        when !_showExports && _items.isNotEmpty)
                      AmeDialogReadFailure(
                        message: error.message,
                        onRetry: () => _load(error.before),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
