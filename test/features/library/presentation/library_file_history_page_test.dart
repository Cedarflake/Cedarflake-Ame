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
  testWidgets("file history actions share the top row and no footer remains", (
    tester,
  ) async {
    await _pumpPage(tester, _backend(records: [_record(1, "sample.png")]));

    final title = tester.getRect(
      find.byKey(const Key("library-file-history-title")),
    );
    final actions = find.byKey(const Key("library-file-history-actions"));
    expect(actions, findsOneWidget);
    for (final key in const [
      "library-file-history-recycle-bin",
      "library-file-history-latest",
      "library-file-history-earlier",
      "library-file-history-mode",
    ]) {
      final action = find.descendant(
        of: actions,
        matching: find.byKey(Key(key)),
      );
      expect(action, findsOneWidget, reason: key);
      final rect = tester.getRect(action);
      expect(
        (rect.center.dy - title.center.dy).abs(),
        lessThan(8),
        reason: key,
      );
      expect(rect.left, greaterThan(title.right), reason: key);
    }
    final list = tester.getRect(find.byType(ListTile).first);
    for (final key in const [
      "library-file-history-recycle-bin",
      "library-file-history-latest",
      "library-file-history-earlier",
      "library-file-history-mode",
    ]) {
      final rect = tester.getRect(find.byKey(Key(key)));
      expect(rect.bottom, lessThanOrEqualTo(list.top), reason: key);
    }
    expect(find.textContaining("重命名 · sample.png"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("empty file history and report views center in the full page", (
    tester,
  ) async {
    final backend = _backend();
    await _pumpPage(tester, backend);
    final page = tester.getRect(
      find.byKey(const Key("library-file-history-page")),
    );
    final empty = tester.getRect(
      find.byKey(const Key("library-file-history-empty")),
    );
    expect(empty.center.dx, moreOrLessEquals(page.center.dx, epsilon: 0.5));
    expect(empty.center.dy, moreOrLessEquals(page.center.dy, epsilon: 0.5));

    await tester.tap(find.byKey(const Key("library-file-history-mode")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("结果清单"));
    await tester.pumpAndSettle();
    expect(backend.exportReads, 1);
    final exportEmpty = tester.getRect(
      find.byKey(const Key("library-file-export-empty")),
    );
    expect(
      exportEmpty.center.dx,
      moreOrLessEquals(page.center.dx, epsilon: 0.5),
    );
    expect(
      exportEmpty.center.dy,
      moreOrLessEquals(page.center.dy, epsilon: 0.5),
    );
    final actions = find.byKey(const Key("library-file-history-actions"));
    expect(
      find.descendant(
        of: actions,
        matching: find.byKey(const Key("library-file-history-recycle-bin")),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: actions,
        matching: find.byKey(const Key("library-file-history-latest")),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: actions,
        matching: find.byKey(const Key("library-file-history-earlier")),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("report pagination stays reachable from the top row", (
    tester,
  ) async {
    final backend = _backend(
      exports: [for (var index = 0; index < 40; index += 1) _export(index + 1)],
    );
    await _pumpPage(tester, backend);
    await tester.tap(find.byKey(const Key("library-file-history-mode")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("结果清单"));
    await tester.pumpAndSettle();

    TextButton button(String key) =>
        tester.widget<TextButton>(find.byKey(Key(key)));

    expect(button("library-file-history-latest").onPressed, isNull);
    expect(button("library-file-history-earlier").onPressed, isNotNull);
    await tester.tap(find.byKey(const Key("library-file-history-earlier")));
    await tester.pumpAndSettle();
    expect(backend.exportBefores, [null, BigInt.from(40)]);
    expect(backend.exportReads, 2);
    expect(button("library-file-history-latest").onPressed, isNotNull);
    expect(button("library-file-history-earlier").onPressed, isNull);
    await tester.tap(find.byKey(const Key("library-file-history-latest")));
    await tester.pumpAndSettle();
    expect(backend.exportBefores, [null, BigInt.from(40), null]);
    expect(backend.exportReads, 3);
    expect(tester.takeException(), isNull);
  });

  for (final tray in [false, true]) {
    for (final reports in [false, true]) {
      final surface = tray ? "tray" : "page";
      final kind = reports ? "reports" : "records";
      testWidgets("$surface retries the failed $kind page", (tester) async {
        final backend = _backend(
          records: [
            for (var id = 1; id <= 40; id++) _record(id, "item-$id.png"),
          ],
          exports: [for (var id = 1; id <= 40; id++) _export(id)],
        );
        final cursor = BigInt.from(40);
        if (reports) {
          backend.failedExportCursor = cursor;
        } else {
          backend.failedHistoryCursor = cursor;
        }
        await _pumpPage(tester, backend, tray: tray);

        final l10n = tester.element(find.byType(Scaffold).first).l10n;
        if (reports) {
          await tester.tap(
            tray
                ? find.text(l10n.fileRecords)
                : find.byKey(const Key("library-file-history-mode")),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text("结果清单"));
          await tester.pumpAndSettle();
        }
        await tester.tap(
          tray
              ? find.text(l10n.earlierRecords)
              : find.byKey(const Key("library-file-history-earlier")),
        );
        await tester.pumpAndSettle();
        final failure = find.byType(AmeDialogReadFailure);
        expect(failure, findsOneWidget);
        await tester.tap(
          find.descendant(of: failure, matching: find.text(l10n.retry)),
        );
        await tester.pumpAndSettle();

        final reads = reports ? backend.exportBefores : backend.historyBefores;
        expect(reads, [null, cursor, cursor]);
        expect(failure, findsNothing);
        expect(find.byType(ListTile), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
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
  destination: "C:\\Pictures\\renamed-$name",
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
  int exportReads = 0;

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
    if (before == null || records.isEmpty) return records;
    return [records.first];
  }

  @override
  Future<List<LibraryFileExport>> exports({
    BigInt? before,
    int limit = 40,
  }) async {
    exportReads += 1;
    exportBefores.add(before);
    if (before != null && before == failedExportCursor) {
      failedExportCursor = null;
      throw StateError("reports unavailable");
    }
    if (before == null) return exportItems;
    return exportItems.isEmpty ? const [] : [exportItems.first];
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
  Future<LibraryFileTask> writeReport(String batchId) =>
      throw UnimplementedError();

  @override
  Future<void> openRecycleBin() async {}
}
