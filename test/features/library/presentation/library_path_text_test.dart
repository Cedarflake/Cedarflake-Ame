import "package:cedarflake_ame/features/library/presentation/widgets/library_path_text.dart";
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";

void main() {
  test("extracts a file name from an adapter-provided display path", () {
    expect(
      displayLibraryFileName(r"C:\Users\Ame\Pictures\very-long-name.png"),
      "very-long-name.png",
    );
  });

  testWidgets("shows the readable full path when a label is truncated", (
    tester,
  ) async {
    const readablePath = r"C:\Users\Example\Documents";
    await tester.pumpWidget(
      const LocalizedTestApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 48,
              child: LibraryPathText(
                text: "Documents",
                path: r"\\?\C:\Users\Example\Documents",
                textKey: Key("truncated-path"),
              ),
            ),
          ),
        ),
      ),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(
      tester.getCenter(find.byKey(const Key("truncated-path"))),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text(readablePath), findsOneWidget);
  });

  testWidgets(
    "a clipped full path is spoken once and remains available on hover",
    (tester) async {
      const path = r"C:\Pictures\Trip\waterfall.png";
      await tester.pumpWidget(
        const LocalizedTestApp(
          home: Scaffold(
            body: SizedBox(
              width: 80,
              child: LibraryPathText(
                text: path,
                path: r"\\?\C:\Pictures\Trip\waterfall.png",
              ),
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.bySemanticsLabel(path));
      expect(node.tooltip, isEmpty);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.text(path)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(path), findsNWidgets(2));
    },
  );

  testWidgets("always exposes the backend-provided readable display path", (
    tester,
  ) async {
    const displayPath = r"C:\Pictures\sample.png";
    await tester.pumpWidget(
      const LocalizedTestApp(
        home: Scaffold(
          body: LibraryPathText(
            text: "sample.png",
            path: displayPath,
            alwaysShowPathTooltip: true,
          ),
        ),
      ),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text("sample.png")));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text(displayPath), findsOneWidget);
  });
}
