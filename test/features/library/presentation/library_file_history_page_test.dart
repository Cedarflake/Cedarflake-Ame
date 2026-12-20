import "dart:async";

import "package:cedarflake_ame/app/presentation/ame_dialog.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/presentation/pages/library_file_history_page.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_history.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_history_tiles.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/localized_test_app.dart";

void main() {
  final mode = find.byKey(const Key("library-file-history-mode"));
  final scrollable = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(scrollable).position;

  Finder row(int id, {required bool reports}) => find.byWidgetPredicate(
    (widget) => reports
        ? widget is LibraryFileExportTile && widget.item.id == BigInt.from(id)
        : widget is LibraryFileRecordTile && widget.item.id == BigInt.from(id),
  );

  Future<void> switchTo(WidgetTester tester, String label) async {
    await tester.tap(mode);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      position(tester).viewportDimension * .8,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget);
  }

  for (final tray in [false, true]) {
    final surface = tray ? "tray" : "page";
    testWidgets(
      "$surface keeps independent offsets and reads older rows only on demand",
      (tester) async {
        final backend = _backend(
          records: [
            for (var id = 40; id >= 1; id--) _record(id, "item-$id.png"),
          ],
          exports: [for (var id = 80; id >= 1; id--) _export(id)],
        );
        await _pumpPage(tester, backend, tray: tray);
        final strings = tester.element(find.byType(Scaffold).first).l10n;
        await scrollTo(tester, row(1, reports: false));
        final recordsOffset = position(tester).pixels;
        expect(backend.historyBefores, [null]);
        expect(backend.exportBefores, isEmpty);
        await switchTo(tester, strings.operationReport);
        expect(backend.exportBefores, [null]);
        await scrollTo(tester, row(41, reports: true));
        expect(row(40, reports: true).hitTestable(), findsOneWidget);
        final reportOffset = position(tester).pixels;
        await switchTo(tester, strings.fileRecords);
        expect(position(tester).pixels, recordsOffset);
        expect(row(1, reports: false).hitTestable(), findsOneWidget);
        await switchTo(tester, strings.operationReport);
        expect(position(tester).pixels, reportOffset);
        await scrollTo(tester, row(1, reports: true));
        position(tester).jumpTo(0);
        await tester.pumpAndSettle();
        expect(row(80, reports: true).hitTestable(), findsOneWidget);
        expect(backend.exportBefores, [null, BigInt.from(41)]);
      },
    );

    for (final reports in [false, true]) {
      final kind = reports ? "reports" : "records";
      testWidgets(
        "$surface retains $kind on failure and retries at the same cursor",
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
          await scrollTo(tester, row(2, reports: reports));
          final failure = find.byType(AmeDialogReadFailure);
          expect(failure, findsOneWidget);
          final reads = reports
              ? backend.exportBefores
              : backend.historyBefores;
          expect(reads, [null, cursor]);
          await tester.tap(
            find.descendant(of: failure, matching: find.text(strings.retry)),
          );
          await tester.pumpAndSettle();

          expect(failure, findsNothing);
          await scrollTo(tester, row(1, reports: reports));
          expect(row(2, reports: reports).hitTestable(), findsOneWidget);
          expect(reads, [null, cursor, cursor]);
        },
      );
    }
  }

  testWidgets(
    "long history can jump back across evicted rows without replaying intervening reads",
    (tester) async {
      final backend = _backend(
        records: [
          for (var id = 325; id >= 1; id--) _record(id, "item-$id.png"),
        ],
      );
      await _pumpPage(tester, backend);
      final strings = tester.element(find.byType(Scaffold).first).l10n;
      for (var i = 0; i < 9; i++) {
        final list = position(tester);
        list.jumpTo(list.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      expect(row(1, reports: false).hitTestable(), findsOneWidget);
      expect(backend.historyBefores, [
        null,
        for (var id = 286; id >= 6; id -= 40) BigInt.from(id),
      ]);
      final list = position(tester);
      list.jumpTo(list.maxScrollExtent - list.viewportDimension);
      await tester.pumpAndSettle();
      final current = row(10, reports: false).hitTestable();
      final top = tester.getTopLeft(current).dy;
      await switchTo(tester, strings.operationReport);
      await switchTo(tester, strings.fileRecords);
      expect(tester.getTopLeft(current).dy, closeTo(top, 1));
      position(tester).jumpTo(0);
      await tester.pumpAndSettle();
      expect(row(325, reports: false).hitTestable(), findsOneWidget);
      expect(backend.historyBefores.length, 10);
      expect(backend.historyBefores.last, isNull);
    },
  );

  testWidgets(
    "report refresh supersedes a pending read without moving the viewport",
    (tester) async {
      final backend = _backend(
        exports: [for (var i = 41; i >= 1; i--) _export(i)],
      );
      final pending = Completer<List<LibraryFileExport>>();
      await _pumpPage(tester, backend);
      final strings = tester.element(find.byType(Scaffold).first).l10n;
      await switchTo(tester, strings.operationReport);
      backend.pending = pending;
      final list = position(tester);
      list.jumpTo(list.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      expect(backend.exportBefores, [null, BigInt.two]);
      final offset = list.pixels;
      await tester.tap(
        find.descendant(
          of: row(2, reports: true),
          matching: find.text(strings.createReport),
        ),
      );
      await tester.pumpAndSettle();
      expect(backend.reportRequests, ["batch-2"]);
      expect(backend.exportBefores, [null, BigInt.two, null, BigInt.two]);
      expect(list.pixels, offset);
      pending.completeError(StateError("retired read"));
      await tester.pumpAndSettle();
      expect(find.byType(AmeDialogReadFailure), findsNothing);
      await scrollTo(tester, row(1, reports: true));
    },
  );
}

Future<void> _pumpPage(
  WidgetTester tester,
  _Backend backend, {
  bool tray = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1100, 700);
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
