import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_viewport.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_quality_page.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/localized_test_app.dart";

void main() {
  testWidgets(
    "quality starts without a model and can retry after a failed start",
    (tester) async {
      final service = _Service(
        const LibraryIndexProgress(LibraryIndexStage.off),
      );
      await _pumpPage(tester, service);
      await tester.tap(find.byKey(const Key("enable-quality")));
      await tester.pumpAndSettle();
      expect(service.requests, [(enable: true, download: false, retry: false)]);
      await tester.tap(find.byKey(const Key("retry-quality")));
      await tester.pumpAndSettle();
      expect(service.requests, [
        (enable: true, download: false, retry: false),
        (enable: true, download: false, retry: true),
      ]);
    },
  );

  testWidgets(
    "retained results can switch issues without starting a new check",
    (tester) async {
      final changes = <LibraryGalleryQuery>[];
      final service = _Service(
        const LibraryIndexProgress(
          LibraryIndexStage.finished,
          completed: 2,
          total: 2,
          cursor: 1,
          hasRecords: true,
          qualityCounts: {
            LibraryQualityIssue.softFocus: 1,
            LibraryQualityIssue.underexposed: 1,
          },
        ),
      );
      await _pumpPage(
        tester,
        service,
        onChanged: changes.add,
        query: const LibraryGalleryQuery(
          metadataFilter: LibraryMetadataFilter(
            quality: (issue: LibraryQualityIssue.softFocus, cursor: 1),
          ),
        ),
      );
      expect(find.byKey(const Key("enable-quality")), findsNothing);
      await tester.tap(find.byKey(const ValueKey("quality-page-underexposed")));
      await tester.pump();
      expect(changes.single.metadataFilter.quality, (
        issue: LibraryQualityIssue.underexposed,
        cursor: 1,
      ));
      expect(service.requests, isEmpty);
    },
  );
}

Future<void> _pumpPage(
  WidgetTester tester,
  _Service service, {
  LibraryGalleryQuery query = const LibraryGalleryQuery(),
  ValueChanged<LibraryGalleryQuery>? onChanged,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(900, 640);
  addTearDown(tester.view.reset);
  final activity = LibraryForegroundReads();
  final index = LibraryPhotoIndexController(
    service,
    LibraryPhotoIndex.quality,
    activity,
  );
  addTearDown(() {
    index.close();
    index.dispose();
    activity.dispose();
  });
  await tester.pumpWidget(
    LocalizedTestApp(
      home: Scaffold(
        body: LibraryQualityPage(
          gallery: const LibraryGalleryViewport(
            header: SizedBox(key: Key("quality-test-header"), height: 104),
            body: SizedBox.shrink(),
            isEmpty: true,
            isLoading: false,
            hasPublishedResults: true,
          ),
          index: index,
          query: query,
          revision: BigInt.one,
          locked: false,
          onChanged: onChanged ?? (_) {},
          onRefresh: (_, {required stillWanted}) =>
              fail("No new quality results are available"),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

class _Service extends Fake implements LibraryPhotoIndexService {
  _Service(this.progress);

  final LibraryIndexProgress progress;
  final requests = <({bool enable, bool download, bool retry})>[];

  @override
  Future<LibraryIndexJob> start(
    LibraryPhotoIndex kind, {
    required bool enable,
    bool download = false,
    required bool retry,
  }) async {
    requests.add((enable: enable, download: download, retry: retry));
    throw StateError("failed to start");
  }

  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async => progress;
}
