import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_fade.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";

void main() {
  for (final motion in ["normal", "disabled", "reduced"]) {
    final reducedMotion = motion != "normal";
    testWidgets("viewer route fades without moving content (motion=$motion)", (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        LocalizedTestApp(
          navigatorKey: navigator,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: motion == "disabled",
              reduceMotion: motion == "reduced",
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  LibraryViewerRoute(
                    context: context,
                    builder: (_) => const Scaffold(body: Text("viewer")),
                  ),
                ),
                child: const Text("open"),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("open"));
      await tester.pump();
      await tester.pump();
      final route = find.byType(LibraryViewerFade);
      final fade = find.descendant(
        of: route,
        matching: find.byType(FadeTransition),
      );
      double opacity() => tester.widget<FadeTransition>(fade).opacity.value;
      final initialBounds = tester.getRect(find.text("viewer"));
      if (reducedMotion) {
        expect(opacity(), 1);
      } else {
        expect(opacity(), 0);
        await tester.pump(const Duration(milliseconds: 60));
        expect(opacity(), greaterThan(1 / 3));
        expect(opacity(), lessThan(1));
        expect(tester.getRect(find.text("viewer")), initialBounds);
        await tester.pumpAndSettle();
        expect(opacity(), 1);
      }
      navigator.currentState!.pop();
      await tester.pump();
      if (!reducedMotion) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(opacity(), greaterThan(0));
        expect(opacity(), lessThan(1));
        expect(tester.getRect(find.text("viewer")), initialBounds);
      }
      await tester.pumpAndSettle();
      expect(find.text("viewer"), findsNothing);
      expect(find.text("open"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
