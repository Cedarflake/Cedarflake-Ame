import "dart:async";

import "package:cedarflake_ame/features/library/application/external_viewer.dart";
import "package:cedarflake_ame/features/library/presentation/pages/external_photo_host.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_frame.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../../support/application_test_bindings.dart";
import "../../../../support/localized_test_app.dart";
import "../../support/external_photos_fixture.dart";

void main() {
  testWidgets(
    "opening another file replaces the viewer behind its active popup",
    (tester) async {
      final paths = StreamController<String>();
      addTearDown(paths.close);
      final navigation = GlobalKey<NavigatorState>();
      final photos = ExternalPhotosFixture();
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            externalPhotosProvider.overrideWithValue(photos),
          ]),
          child: LocalizedTestApp(
            navigatorKey: navigation,
            home: ExternalPhotoHost(
              paths: paths.stream,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      Future<void> open(String name) async {
        paths.add(name);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      await open("first.png");
      final viewer = tester.element(find.byType(LibraryViewerFrame));
      final previous = ModalRoute.of(viewer)!;
      unawaited(
        showDialog<void>(context: viewer, builder: (_) => const AlertDialog()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(previous.isCurrent, isFalse);
      await open("next.png");
      expect(previous.isCurrent, isTrue);
      photos.complete("first.png");
      await tester.pump();
      expect(photos.inspections, contains("next.png"));
      expect(photos.sourceReads, 0);
      navigation.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(navigation.currentState!.canPop(), isFalse);
    },
  );
}
