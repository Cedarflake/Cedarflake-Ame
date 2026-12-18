import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../application/library_file_operations.dart";
import "../../domain/library_file_operations.dart";
import "library_file_export_details.dart";
import "library_path_text.dart";

class LibraryFileExportHistory extends ConsumerWidget {
  const LibraryFileExportHistory({
    required this.items,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onWrite,
    super.key,
  });

  final List<LibraryFileExport> items;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<LibraryFileExport> onWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(libraryFileActionsProvider).busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: AmeLoadingContent(
            isLoading: loading && items.isEmpty,
            semanticsLabel: context.l10n.loadingReport,
            child: switch ((items.isEmpty, error, loading)) {
              (true, final String message, _) => AmeDialogReadFailure(
                message: message,
                onRetry: onRetry,
              ),
              (true, null, false) => Center(
                child: Text(context.l10n.noExportHistory),
              ),
              _ => AmeScrollMotion(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final status = switch (item.reportState) {
                      LibraryFileReportState.pending =>
                        context.l10n.reportPending,
                      LibraryFileReportState.notNeeded =>
                        context.l10n.noReportNeeded,
                      LibraryFileReportState.written =>
                        context.l10n.reportSaved,
                      LibraryFileReportState.failed =>
                        context.l10n.reportWriteFailedStatus,
                    };
                    final counts = [
                      if (item.selected > 0)
                        context.l10n.fileCount(item.selected),
                      if (item.skipped > 0)
                        context.l10n.filesSkipped(item.skipped),
                    ];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      leading: const Icon(Symbols.description_rounded),
                      title: Text(status),
                      subtitle: Text(
                        [
                          if (counts.isNotEmpty) counts.join(" · "),
                          displayLibraryPath(item.directory),
                        ].join("\n"),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => LibraryFileExportDetails(
                          item: item,
                          status: status,
                        ),
                      ),
                      trailing:
                          item.reportState == LibraryFileReportState.notNeeded
                          ? null
                          : TextButton(
                              onPressed: busy ? null : () => onWrite(item),
                              child: Text(
                                item.reportState ==
                                        LibraryFileReportState.pending
                                    ? context.l10n.createReport
                                    : context.l10n.regenerate,
                              ),
                            ),
                    );
                  },
                ),
              ),
            },
          ),
        ),
        if (error case final message? when items.isNotEmpty)
          AmeDialogReadFailure(message: message, onRetry: onRetry),
      ],
    );
  }
}
