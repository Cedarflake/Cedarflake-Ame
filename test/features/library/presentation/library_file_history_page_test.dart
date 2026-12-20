import "dart:async";

import "package:cedarflake_ame/app/presentation/ame_dialog.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/presentation/pages/library_file_history_page.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_history.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/localized_test_app.dart";

void main() {
  final mode = find.byKey(const Key("library-file-history-mode"));
  final earlier = find.byKey(const Key("library-file-history-earlier"));
  final latest = find.byKey(const Key("library-file-history-latest"));

  Future<void> switchTo(WidgetTester tester, String label) async {
    await tester.tap(mode);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final tray in [false, true]) {
    final surface = tray ? "tray" : "page";
    testWidgets(
      "$surface keeps the report page and stops at an exact page boundary",
      (tester) async {
        final backend = _backend(
          records: [
            for (var id = 40; id >= 1; id--) _record(id, "item-$id.png"),
          ],
          exports: [for (var id = 80; id >= 1; id--) _export(id)],
        );
        await _pumpPage(tester, backend, tray: tray);
        final strings = tester.element(find.byType(Scaffold).first).l10n;
        expect(backend.exportBefores, isEmpty);
        expect(tester.widget<TextButton>(earlier).onPressed, isNull);
        await switchTo(tester, strings.operationReport);
        expect(tester.widget<TextButton>(latest).onPressed, isNull);
        final newest = find.textContaining("Export80").hitTestable();
        await tester.drag(find.byType(ListView), const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(newest, findsNothing);
        await tester.tap(earlier);
        await tester.pumpAndSettle();
        expect(find.textContaining("Export40"), findsOneWidget);
        expect(tester.widget<TextButton>(earlier).onPressed, isNull);
        await switchTo(tester, strings.fileRecords);
        expect(find.textContaining("item-40.png"), findsOneWidget);
        await switchTo(tester, strings.operationReport);
        expect(find.textContaining("Export40"), findsOneWidget);
        expect(backend.exportBefores, [null, BigInt.from(41)]);
        await tester.tap(latest);
        await tester.pumpAndSettle();
        expect(newest, findsOneWidget);
        expect(backend.exportBefores, [null, BigInt.from(41), null]);
      },
    );

    for (final reports in [false, true]) {
      final kind = reports ? "reports" : "records";
      testWidgets(
        "$surface retains results and retries the requested $kind page",
        (tester) async {
          final backend = _backend(
            records: [
              for (var id = 41; id >= 1; id--) _record(id, "item-$id.png"),
            ],
            exports: [for (var id = 41; id >= 1; id--) _export(id)],
          );
          final cursor = BigInt.two;
          if (reports) {
            backend.failedExportCursor = cursor;
          } else {
            backend.failedHistoryCursor = cursor;
          }
          await _pumpPage(tester, backend, tray: tray);
          final strings = tester.element(find.byType(Scaffold).first).l10n;
          if (reports) await switchTo(tester, strings.operationReport);
          await tester.tap(earlier);
          await tester.pumpAndSettle();
          final failure = find.byType(AmeDialogReadFailure);
          expect(failure, findsOneWidget);
          expect(
            find.textContaining(reports ? "Export41" : "item-41.png"),
            findsOneWidget,
          );
          await tester.tap(
            find.descendant(of: failure, matching: find.text(strings.retry)),
          );
          await tester.pumpAndSettle();

          final reads = reports
              ? backend.exportBefores
              : backend.historyBefores;
          expect(reads, [null, cursor, cursor]);
          expect(failure, findsNothing);
          expect(find.byType(ListTile), findsOneWidget);
          expect(
            find.textContaining(reports ? "Export1" : "item-1.png"),
            findsOneWidget,
          );
          expect(tester.widget<TextButton>(earlier).onPressed, isNull);
        },
      );
    }
  }

  testWidgets(
    "a finished report supersedes an older read without changing the requested page",
    (tester) async {
      final backend = _backend(
        exports: [for (var i = 41; i >= 1; i--) _export(i)],
      );
      final pending = Completer<List<LibraryFileExport>>();
      await _pumpPage(tester, backend);
      final strings = tester.element(find.byType(Scaffold).first).l10n;
      await switchTo(tester, strings.operationReport);
      backend.pending = pending;
      await tester.tap(earlier);
      await tester.pump();
      await tester.tap(find.text(strings.createReport).first);
      await tester.pumpAndSettle();
      expect(backend.reportRequests, ["batch-41"]);
      expect(backend.exportBefores, [null, BigInt.two, BigInt.two]);
      expect(find.textContaining("Export1"), findsOneWidget);
      pending.completeError(StateError("retired read"));
      await tester.pumpAndSettle();
      expect(find.byType(AmeDialogReadFailure), findsNothing);
      expect(find.textContaining("Export1"), findsOneWidget);
    },
  );
}

Future<void> _pumpPage(
  WidgetTester tester,
  _Backend backend, {
  bool tray = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(900, 640);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
      child: LocalizedTestApp(
        home: tray
            ? Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showLibraryFileHistory(context),
                    child: const Text("Open tray"),
                  ),
                ),
              )
            : const Scaffold(body: LibraryFileHistoryPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (tray) {
    await tester.tap(find.text("Open tray"));
    await tester.pumpAndSettle();
  }
}

LibraryFileRecord _record(int id, String name) => LibraryFileRecord(
  id: BigInt.from(id),
  action: LibraryFileAction.rename,
  source: "C:\\Pictures\\$name",
  destination: "C:\\Pictures\\renamed-$id.png",
  phase: LibraryFileRecordPhase.published,
  updatedAt: DateTime(2026, 12, 18),
  canContinueMove: false,
  canOpenRecycleBin: false,
  target: LibraryOrganizationTarget(
    assetId: "asset-$id",
    locationId: "location-$id",
    sourceGeneration: BigInt.one,
  ),
  canRetry: false,
);

LibraryFileExport _export(int id) => LibraryFileExport(
  id: BigInt.from(id),
  batchId: "batch-$id",
  directory: "C:\\Pictures\\Export$id",
  selected: 1,
  skipped: 0,
  createdAt: DateTime(2026, 12, 18),
  reportState: LibraryFileReportState.pending,
);

_Backend _backend({
  List<LibraryFileRecord> records = const [],
  List<LibraryFileExport> exports = const [],
}) => _Backend(records: records, exportItems: exports);

class _Backend implements LibraryFileOperations {
  _Backend({required this.records, required this.exportItems});

  final List<LibraryFileRecord> records;
  final List<LibraryFileExport> exportItems;
  final List<BigInt?> exportBefores = [];
  final List<BigInt?> historyBefores = [];
  BigInt? failedHistoryCursor;
  BigInt? failedExportCursor;
  final reportRequests = <String>[];
  Completer<List<LibraryFileExport>>? pending;

  @override
  Future<List<LibraryFileRecord>> history({
    BigInt? before,
    int limit = 40,
  }) async {
    historyBefores.add(before);
    if (before != null && before == failedHistoryCursor) {
      failedHistoryCursor = null;
      throw StateError("history unavailable");
    }
    return records
        .where((e) => before == null || e.id < before)
        .take(limit)
        .toList();
  }

  @override
  Future<List<LibraryFileExport>> exports({
    BigInt? before,
    int limit = 40,
  }) async {
    exportBefores.add(before);
    if (before != null && before == failedExportCursor) {
      failedExportCursor = null;
      throw StateError("reports unavailable");
    }
    final next = pending;
    pending = null;
    if (next != null) return next.future;
    return exportItems
        .where((e) => before == null || e.id < before)
        .take(limit)
        .toList();
  }

  @override
  Future<LibraryFileSelectionDraft> open(LibraryFileSelection selection) =>
      throw UnimplementedError();

  @override
  Future<LibraryFileTask> recover(
    List<BigInt> ids, {
    required bool continueMove,
    required LibraryFileStartAdmission admission,
  }) => throw UnimplementedError();

  @override
  Future<LibraryFileTask> writeReport(String batchId) async {
    reportRequests.add(batchId);
    return _ReportTask();
  }

  @override
  Future<void> openRecycleBin() async {}
}

class _ReportTask implements LibraryFileTask {
  @override
  Future<LibraryFileProgress> progress() async =>
      const LibraryFileProgress(phase: LibraryFileTaskPhase.finished);
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}
