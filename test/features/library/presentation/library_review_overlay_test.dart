import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_review.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_organization_mode.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_header_actions.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_gallery_viewport.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_review_toolbar.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_review_mode_notice.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";
import "../support/library_review_fixture.dart";

void main() {
  testWidgets(
    "review actions sit below browsing actions and leave the gallery bottom clear",
    (tester) async {
      final service = ReviewServiceFixture()
        ..saved = const LibraryReviewContinuation(
          LibraryContinuationStatus.anchorUnavailable,
        );
      final surface = ReviewSurfaceFixture();
      final mode = LibraryOrganizationMode(service, surface);
      addTearDown(mode.dispose);
      final navigation = reviewWorkspaces(mode);
      addTearDown(navigation.dispose);
      await navigation.select(LibraryWorkspace.review);
      var imageTaps = 0;
      await tester.pumpWidget(
        LocalizedTestApp(
          home: Scaffold(
            body: LibraryGalleryViewport(
              header: LibraryGalleryHeaderActions(
                primary: TextButton(onPressed: () {}, child: const Text("选择")),
                secondary: LibraryReviewToolbar(mode: mode),
              ),
              isEmpty: false,
              hasPublishedResults: true,
              isLoading: false,
              body: GestureDetector(
                key: const Key("photos"),
                behavior: HitTestBehavior.opaque,
                onTap: () => imageTaps++,
                child: const ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      );
      final viewport = tester.getRect(find.byType(LibraryGalleryViewport));
      final queues = find.byKey(const Key("library-review-queues"));
      final browsing = find.widgetWithText(TextButton, "选择");
      expect(browsing.hitTestable(), findsOneWidget);
      expect(queues.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(browsing).bottom,
        lessThanOrEqualTo(tester.getRect(queues).top),
      );
      expect(find.byKey(const Key("library-review-resume")), findsNothing);
      await tester.tapAt(Offset(viewport.left + 32, viewport.bottom - 32));
      expect(imageTaps, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("mode failures use the shared top notice and retain retry", (
    tester,
  ) async {
    final surface = ReviewSurfaceFixture();
    final mode = LibraryOrganizationMode(ReviewServiceFixture(), surface);
    addTearDown(mode.dispose);
    final navigation = reviewWorkspaces(mode);
    addTearDown(navigation.dispose);
    await navigation.select(LibraryWorkspace.review);
    surface.publishing = () async => throw StateError("Query unavailable");
    await mode.selectQueue(LibraryOrganizationQueue.deferred);
    await tester.pumpWidget(
      LocalizedTestApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: mode,
            builder: (_, _) => LibraryGalleryViewport(
              header: const SizedBox(height: 80),
              body: const SizedBox.expand(),
              isEmpty: false,
              hasPublishedResults: true,
              isLoading: false,
              notice: LibraryReviewModeNotice(mode: mode),
            ),
          ),
        ),
      ),
    );
    final retry = find.byKey(const Key("library-review-retry"));
    expect(find.text(mode.problem!.resolve(testChinese)), findsOneWidget);
    expect(retry.hitTestable(), findsOneWidget);
    surface.publishing = null;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(mode.problem, isNull);
    expect(mode.queue, LibraryOrganizationQueue.deferred);
    expect(retry, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
