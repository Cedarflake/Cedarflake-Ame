import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_dialog_diagnostic.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_file_operations.dart";
import "../../domain/library_file_operations.dart";
import "../library_file_strings.dart";
import "../coordination/library_file_action.dart";
import "library_file_export_details.dart";
import "library_path_text.dart";

const _historyRowShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(12)),
);

class LibraryFileRecordTile extends ConsumerWidget {
  const LibraryFileRecordTile({
    required this.item,
    required this.busy,
    super.key,
  });

  final LibraryFileRecord item;
  final bool busy;
  String get _name => item.source.split(RegExp(r"[\\/]")).last;

  Future<void> _recover(
    BuildContext context,
    WidgetRef ref, {
    bool continueMove = false,
  }) async {
    if (continueMove) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AmeDialog(
          title: context.l10n.confirmContinueMove,
          content: AmeDialogItem(
            icon: Symbols.drive_file_move_rounded,
            title: _name,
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
      if (accepted != true || !context.mounted) return;
    }
    await ref.read(libraryFileActionsProvider.notifier).recover([
      item.id,
    ], continueMove: continueMove);
  }

  Future<void> _retry(BuildContext context, WidgetRef ref) async {
    await showLibraryFileAction(
      context: context,
      ref: ref,
      selection: LibraryFilesAtLocations([item.target]),
      action: item.action == LibraryFileAction.deletePermanently
          ? LibraryFileAction.recycle
          : item.action,
      initialName: _name,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = LibraryFileStrings.action(context.l10n, item.action);
    final operation = item.updateOriginal
        ? "$action · ${context.l10n.metadataOriginal}"
        : action;
    final status = item.failure == null
        ? LibraryFileStrings.phase(context.l10n, item.phase)
        : LibraryFileStrings.failure(
            context.l10n,
            item.failure,
            action: item.action,
          );
    final actions = <Widget>[
      if (item.canRetry)
        TextButton(
          onPressed: busy ? null : () => _retry(context, ref),
          child: Text(context.l10n.retry),
        ),
      if (item.canContinueMove)
        TextButton(
          onPressed: busy
              ? null
              : () => _recover(context, ref, continueMove: true),
          child: Text(context.l10n.continueMove),
        )
      else if (const {
        LibraryFileRecordPhase.prepared,
        LibraryFileRecordPhase.nameOccupied,
        LibraryFileRecordPhase.executing,
        LibraryFileRecordPhase.removingSource,
        LibraryFileRecordPhase.nativeCompleted,
        LibraryFileRecordPhase.uncertain,
      }.contains(item.phase))
        TextButton(
          onPressed: busy ? null : () => _recover(context, ref),
          child: Text(context.l10n.checkResults),
        ),
    ];
    return ListTile(
      onTap: item.detail == null
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (context) => AmeDialog(
                title: context.l10n.fileOperationDetails,
                content: AmeDialogDiagnostic(detail: item.detail!),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.l10n.acknowledge),
                  ),
                ],
              ),
            ),
      shape: _historyRowShape,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      leading: const Icon(Symbols.draft_rounded),
      title: Text(
        "$operation · $_name",
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(status),
          LibraryPathText(
            text: displayLibraryPath(item.destination ?? item.source),
            path: item.destination ?? item.source,
          ),
        ],
      ),
      trailing: actions.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: actions),
    );
  }
}

class LibraryFileExportTile extends ConsumerWidget {
  const LibraryFileExportTile({
    required this.item,
    required this.busy,
    super.key,
  });

  final LibraryFileExport item;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = switch (item.reportState) {
      LibraryFileReportState.pending => context.l10n.reportPending,
      LibraryFileReportState.notNeeded => context.l10n.noReportNeeded,
      LibraryFileReportState.written => context.l10n.reportSaved,
      LibraryFileReportState.failed => context.l10n.reportWriteFailedStatus,
    };
    final counts = [
      if (item.selected > 0) context.l10n.fileCount(item.selected),
      if (item.skipped > 0) context.l10n.filesSkipped(item.skipped),
    ];
    return ListTile(
      shape: _historyRowShape,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
        builder: (context) =>
            LibraryFileExportDetails(item: item, status: status),
      ),
      trailing: item.reportState == LibraryFileReportState.notNeeded
          ? null
          : TextButton(
              onPressed: busy
                  ? null
                  : () => ref
                        .read(libraryFileActionsProvider.notifier)
                        .writeReport(item.batchId),
              child: Text(
                item.reportState == LibraryFileReportState.pending
                    ? context.l10n.createReport
                    : context.l10n.regenerate,
              ),
            ),
    );
  }
}
