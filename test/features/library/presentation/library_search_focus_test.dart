import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/retained_scan_fixture.dart";

void main() {
  testWidgets("trailing search options preserve the entered query", (
    tester,
  ) async {
    await _show(tester);
    await tester.enterText(find.byKey(const Key("library-search")), "20");
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    final input = find.byType(EditableText);
    final options = find.byKey(const Key("library-search-menu"));
    expect(
      tester.getRect(options).left,
      greaterThan(tester.getRect(input).right),
    );
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(find.text("整个图库"), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input).controller.text, "20");
    expect(find.text("整个图库"), findsNothing);
  });

  testWidgets("uncommitted removal failure does not interrupt another search", (
    tester,
  ) async {
    final fixture = await _showFailedRemoval(tester);
    final pending = fixture.catalog.pendingLoad = Completer<LibrarySnapshot>();
    await tester.enterText(find.byKey(const Key("library-search")), "2");
    final input = tester.widget<EditableText>(find.byType(EditableText));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fixture.state.isRefreshingQuery, isTrue);
    expect(input.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText("20");
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(fixture.state.query.searchText, "20");
    pending.complete(
      fixture.catalog.snapshot(const LibraryGalleryQuery(searchText: "2")),
    );
    await tester.pump();
    await tester.pump();
    expect(fixture.state.query.searchText, "20");
    expect(input.focusNode.hasFocus, isTrue);
    expect(fixture.catalog.removedIds, isEmpty);
  });

  for (final fails in [false, true]) {
    testWidgets(
      "a dismissed removal stays closed after search ${fails ? "fails" : "succeeds"}",
      (tester) async {
        final fixture = await _showFailedRemoval(tester);
        final pending = fixture.catalog.pendingLoad =
            Completer<LibrarySnapshot>();
        const query = LibraryGalleryQuery(searchText: "2");
        await tester.enterText(
          find.byKey(const Key("library-search")),
          query.searchText,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(fixture.state.isRefreshingQuery, isTrue);
        expect(fixture.catalog.pendingLoad, isNull);

        final dismiss = find.byKey(const Key("library-task-dismiss-button"));
        await tester.tap(dismiss);
        await tester.pump();
        expect(fixture.state.isRefreshingQuery, isTrue);
        expect(fixture.state.taskKind, isNull);
        expect(fixture.state.removingRootId, isNull);
        expect(dismiss, findsNothing);

        if (fails) {
          pending.completeError(StateError("query unavailable"));
        } else {
          pending.complete(fixture.catalog.snapshot(query));
        }
        await tester.pump();
        await tester.pump();
        final state = fixture.state;
        if (fails) {
          final failure = state.queryActivity as LibraryQueryFailed;
          expect(failure.requestedQuery.searchText, query.searchText);
          expect(state.query.searchText, isEmpty);
        } else {
          expect(state.queryActivity, isA<LibraryQueryIdle>());
          expect(state.query.searchText, query.searchText);
        }
        expect(state.status, LibraryStatus.completed);
        expect(state.taskKind, isNull);
        expect(state.removingRootId, isNull);
        expect(state.removingRootDisplayPath, isNull);
        expect(state.errorMessage, isNull);
        expect(state.roots, contains(otherPublishedRoot));
        expect(fixture.catalog.removedIds, isEmpty);
        expect(dismiss, findsNothing);
      },
    );
  }

  testWidgets(
    "search keeps focus while a newer query supersedes a pending read",
    (tester) async {
      final fixture = await _show(tester);
      final oldQuery = fixture.catalog.pendingLoad =
          Completer<LibrarySnapshot>();
      await tester.enterText(find.byKey(const Key("library-search")), "2");
      final input = tester.widget<EditableText>(find.byType(EditableText));
      expect(input.focusNode.hasFocus, isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      expect(fixture.state.isRefreshingQuery, isTrue);
      expect(input.focusNode.hasFocus, isTrue);

      final newQuery = fixture.catalog.pendingLoad =
          Completer<LibrarySnapshot>();
      tester.testTextInput.enterText("20");
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        (fixture.state.queryActivity as LibraryQueryLoading)
            .requestedQuery
            .searchText,
        "20",
      );
      expect(input.focusNode.hasFocus, isTrue);
      newQuery.complete(
        fixture.catalog.snapshot(const LibraryGalleryQuery(searchText: "20")),
      );
      await tester.pump();
      await tester.pump();
      expect(fixture.state.query.searchText, "20");
      expect(input.focusNode.hasFocus, isTrue);

      oldQuery.complete(
        fixture.catalog.snapshot(const LibraryGalleryQuery(searchText: "2")),
      );
      await tester.pump();
      await tester.pump();
      expect(fixture.state.query.searchText, "20");
      expect(input.focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText("200");
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(fixture.state.query.searchText, "200");
      expect(input.focusNode.hasFocus, isTrue);
      expect(fixture.scanner.startedRoots, isEmpty);
    },
  );

  testWidgets("failed search leaves focus ready for corrected text", (
    tester,
  ) async {
    final fixture = await _show(tester);
    final pending = fixture.catalog.pendingLoad = Completer<LibrarySnapshot>();
    await tester.enterText(find.byKey(const Key("library-search")), "bad");
    final input = tester.widget<EditableText>(find.byType(EditableText));
    await tester.pump(const Duration(milliseconds: 300));
    pending.completeError(StateError("query unavailable"));
    await tester.pump();
    await tester.pump();
    expect(fixture.state.queryActivity, isA<LibraryQueryFailed>());
    expect(input.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText("good");
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(fixture.state.query.searchText, "good");
    expect(input.focusNode.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });
}

Future<RetainedScanFixture> _showFailedRemoval(WidgetTester tester) async {
  final fixture = await _show(tester);
  await fixture.controller.cancelScan();
  fixture.catalog.unregisterFailure = StateError("unregister unavailable");
  expect(await fixture.controller.unregisterRoot(otherPublishedRoot), isFalse);
  // Any unintended retry during search would now register as a removal.
  fixture.catalog.unregisterFailure = null;
  await tester.pump();
  expect(fixture.state.status, LibraryStatus.failed);
  expect(fixture.state.taskKind, LibraryTaskKind.remove);
  expect(fixture.state.removingRootId, otherPublishedRoot.id);
  expect(fixture.state.isRemovalCommitted, isFalse);
  return fixture;
}

Future<RetainedScanFixture> _show(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final fixture = RetainedScanFixture();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: fixture.container,
      child: const AmeApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
  return fixture;
}
