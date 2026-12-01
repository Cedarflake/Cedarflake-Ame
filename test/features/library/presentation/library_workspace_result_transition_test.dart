import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_workspace_result_transition.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets(
    "workspace result publication animates once and retains its child",
    (tester) async {
      var destination = LibraryWorkspace.gallery;
      var hasResults = true;
      var reducedMotion = false;
      late Animation<double> opacity;
      final childKey = GlobalKey();

      Future<void> render() => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reducedMotion),
            child: LibraryWorkspaceResultTransition(
              destination: destination,
              hasResults: hasResults,
              builder: (context, animation) {
                opacity = animation;
                return FadeTransition(
                  opacity: animation,
                  child: Material(child: TextField(key: childKey)),
                );
              },
            ),
          ),
        ),
      );

      await render();
      final retained = childKey.currentState;
      expect(opacity.value, 1);
      destination = LibraryWorkspace.albums;
      hasResults = false;
      await render();
      expect(opacity.value, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(opacity.value, 0);
      hasResults = true;
      await render();
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity.value, greaterThan(0));
      expect(opacity.value, lessThan(1));
      await tester.pumpAndSettle();
      await render();
      expect(opacity.value, 1);
      expect(childKey.currentState, same(retained));

      destination = LibraryWorkspace.gallery;
      await render();
      await tester.pump(const Duration(milliseconds: 40));
      destination = LibraryWorkspace.albums;
      hasResults = false;
      await render();
      await tester.pumpAndSettle();
      expect(opacity.value, 0);
      reducedMotion = true;
      hasResults = true;
      await render();
      expect(opacity.value, 1);
      expect(childKey.currentState, same(retained));
    },
  );
}
