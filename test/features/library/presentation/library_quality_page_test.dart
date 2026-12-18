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
  testWidgets("empty quality state starts centered in the full content area", (
    tester,
  ) async {
    await _pumpPage(tester, _service());
    _expectCentered(tester);
    expect(find.byKey(const Key("enable-quality")), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("quality categories keep an empty result centered in the page", (
    tester,
  ) async {
    await _pumpPage(
      tester,
      _service(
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
      ),
      query: const LibraryGalleryQuery(
        metadataFilter: LibraryMetadataFilter(
          quality: (issue: LibraryQualityIssue.softFocus, cursor: 1),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey("quality-page-softFocus")),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey("quality-page-underexposed")),
      findsOneWidget,
    );
    _expectCentered(tester);
    expect(tester.takeException(), isNull);
  });
}

void _expectCentered(WidgetTester tester) {
  final page = tester.getRect(find.byKey(const Key("quality-page")));
  final message = tester.getRect(
    find.byKey(const Key("library-quality-message")),
  );
  expect(message.center.dx, moreOrLessEquals(page.center.dx, epsilon: 0.5));
  expect(message.center.dy, moreOrLessEquals(page.center.dy, epsilon: 0.5));
}

Future<void> _pumpPage(
  WidgetTester tester,
  _Service service, {
  LibraryGalleryQuery query = const LibraryGalleryQuery(),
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
          onChanged: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

_Service _service([
  LibraryIndexProgress progress = const LibraryIndexProgress(
    LibraryIndexStage.off,
  ),
]) => _Service(progress);

class _Service extends Fake implements LibraryPhotoIndexService {
  _Service(this.progress);

  final LibraryIndexProgress progress;

  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async => progress;
}
