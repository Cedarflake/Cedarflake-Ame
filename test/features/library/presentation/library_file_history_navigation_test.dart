import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_feedback.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/localized_test_app.dart";
import "../support/library_organization_fixture.dart";
import "../support/library_review_fixture.dart";
import "support/library_screen_fixture.dart";

void main() {
  testWidgets("file history uses the shared Organize workspace transition", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = _fixture();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: fixture.container,
        child: const AmeApp(),
      ),
    );
    await tester.pumpAndSettle();
    final strings = tester
        .element(find.byKey(const Key("library-more-menu")))
        .l10n;
    await tester.tap(find.byKey(const Key("library-more-menu")));
    await tester.pumpAndSettle();
    await tester.tap(find.text(strings.selectAll));
    await tester.pumpAndSettle();
    final selecting = find.byKey(const Key("library-cancel-selection"));
    expect(selecting, findsOneWidget);
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("library-file-history-page")), findsNothing);

    await tester.tap(find.byKey(const Key("organize-history")));
    final transition = find.byKey(
      const Key("library-file-history-page-transition"),
    );
    final opacities = <double>[];
    for (var frame = 0; frame < 180; frame += 1) {
      await tester.pump(const Duration(milliseconds: 16));
      if (transition.evaluate().isNotEmpty) {
        final value = tester.widget<FadeTransition>(transition).opacity.value;
        opacities.add(value);
        if (value >= 0.999) break;
      }
    }
    expect(opacities.any((value) => value > 0 && value < 1), isTrue);
    await tester.pumpAndSettle();

    expect(
      fixture.container.read(libraryWorkbenchControllerProvider),
      LibraryWorkspace.fileHistory,
    );
    expect(find.byKey(const Key("library-file-history-page")), findsOneWidget);
    expect(find.textContaining("sample.png"), findsOneWidget);
    expect(fixture.backend.historyReads, 1);
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key("organize-history")))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<NavigationRail>(
            find.byKey(const Key("library-function-rail")),
          )
          .selectedIndex,
      2,
    );
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.widget<FadeTransition>(transition).opacity.value, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      fixture.container.read(libraryWorkbenchControllerProvider),
      LibraryWorkspace.gallery,
    );
    expect(find.byKey(const Key("library-file-history-page")), findsNothing);
    expect(selecting, findsNothing);

    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("organize-history")));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key("library-file-history-page")), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("gallery More menu opens the file history tray", (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = _fixture();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: fixture.container,
        child: const AmeApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("library-more-menu")));
    await tester.pumpAndSettle();
    final strings = tester
        .element(find.byKey(const Key("library-more-menu")))
        .l10n;
    await tester.tap(find.text(strings.fileOperationHistory));
    await tester.pumpAndSettle();

    expect(
      fixture.container.read(libraryWorkbenchControllerProvider),
      LibraryWorkspace.gallery,
    );
    expect(find.byKey(const Key("library-file-history-page")), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.textContaining("sample.png"), findsOneWidget);
    expect(fixture.backend.historyReads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets("file operation feedback opens the history tray", (tester) async {
    final backend = _HistoryBackend();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
        child: LocalizedTestApp(
          home: Scaffold(
            body: LibraryFileFeedback(
              activity: const LibraryFileActivity(
                action: LibraryFileAction.rename,
                progress: LibraryFileProgress(
                  phase: LibraryFileTaskPhase.finished,
                  total: 1,
                  processed: 1,
                  published: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final strings = tester.element(find.byType(LibraryFileFeedback)).l10n;
    await tester.tap(find.text(strings.viewHistory));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.textContaining("sample.png"), findsOneWidget);
    expect(backend.historyReads, 1);
    expect(tester.takeException(), isNull);
  });
}

_Fixture _fixture() {
  final state = populatedScreenState(totalItems: 1);
  final catalog = RecordingQueryCatalog(
    LibrarySnapshot(
      catalogPath: state.catalogPath!,
      revision: state.catalogRevision!,
      queryId: state.queryId,
      roots: state.roots,
      assets: state.assets,
    ),
  );
  final backend = _HistoryBackend();
  final container = ProviderContainer(
    overrides: applicationTestOverrides([
      initialLibraryStateProvider.overrideWithValue(state),
      libraryCatalogProvider.overrideWithValue(catalog),
      libraryOrganizationProvider.overrideWithValue(
        OrganizationServiceFixture(),
      ),
      libraryReviewProvider.overrideWithValue(ReviewServiceFixture()),
      libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
      libraryFileOperationsProvider.overrideWithValue(backend),
    ]),
  );
  addTearDown(container.dispose);
  return (container: container, backend: backend);
}

typedef _Fixture = ({ProviderContainer container, _HistoryBackend backend});

class _HistoryBackend implements LibraryFileOperations {
  int historyReads = 0;

  final List<LibraryFileRecord> records = [
    LibraryFileRecord(
      id: BigInt.one,
      action: LibraryFileAction.rename,
      source: r"C:\Pictures\sample.png",
      destination: r"C:\Pictures\renamed.png",
      phase: LibraryFileRecordPhase.published,
      updatedAt: DateTime(2026, 12, 18),
      canContinueMove: false,
      canOpenRecycleBin: false,
      target: LibraryOrganizationTarget(
        assetId: "asset-1",
        locationId: "location-1",
        sourceGeneration: BigInt.one,
      ),
      canRetry: false,
    ),
  ];

  @override
  Future<List<LibraryFileRecord>> history({
    BigInt? before,
    int limit = 40,
  }) async {
    historyReads += 1;
    return records;
  }

  @override
  Future<List<LibraryFileExport>> exports({
    BigInt? before,
    int limit = 40,
  }) async => const [];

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
  Future<void> openRecycleBin() => throw UnimplementedError();
}
