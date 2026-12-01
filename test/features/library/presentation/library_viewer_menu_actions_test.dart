import "dart:async";

import "package:cedarflake_ame/app/presentation/ame_theme.dart";
import "package:cedarflake_ame/features/library/application/library_platform_actions.dart";
import "package:cedarflake_ame/features/library/application/ports/library_platform_actions.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_more_menu.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_open_actions.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/localized_test_app.dart";

void main() {
  for (final locale in [
    const Locale("zh"),
    const Locale("en"),
    const Locale("ja"),
  ]) {
    testWidgets("viewer submenus dispatch each action in $locale", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1100, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final invoked = <String>[];
      var viewerNavigation = 0;
      await tester.pumpWidget(
        LocalizedTestApp(
          locale: locale,
          theme: buildAmeTheme(locale: locale),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          home: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  viewerNavigation += 1,
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  viewerNavigation += 1,
            },
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomLeft,
                child: LibraryViewerMoreMenu(
                  onCopyImage: () => invoked.add("copy-image"),
                  onCopyPath: () => invoked.add("copy-path"),
                  onRevealFile: () => invoked.add("reveal-file"),
                  onOpenDefaultApplication: () =>
                      invoked.add("open-default-application"),
                  onChooseApplication: () => invoked.add("choose-application"),
                  onDelete: () => invoked.add("delete-file"),
                  builder: (context, open, focus) => IconButton(
                    key: const Key("more"),
                    focusNode: focus,
                    onPressed: open,
                    icon: const Icon(Icons.more_horiz),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final triggerFocus = tester
          .widget<IconButton>(find.byKey(const Key("more")))
          .focusNode!;
      for (final action in [
        "copy-image",
        "copy-path",
        "reveal-file",
        "open-default-application",
        "choose-application",
        "delete-file",
      ]) {
        await tester.tap(find.byKey(const Key("more")));
        await tester.pumpAndSettle();
        if (action != "delete-file") {
          final submenu = action.startsWith("copy") ? "copy" : "open";
          await tester.tap(find.byKey(Key("viewer-$submenu-submenu")));
          await tester.pumpAndSettle();
        }
        final item = find.byKey(Key("viewer-$action"));
        expect(item.hitTestable(), findsOneWidget);
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(invoked.last, action);
        expect(find.byKey(const Key("viewer-copy-submenu")), findsNothing);
        expect(triggerFocus.hasFocus, isFalse);
      }
      expect(invoked.length, 6);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(triggerFocus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_menuFocus(tester, "viewer-copy-submenu").hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_menuFocus(tester, "viewer-open-submenu").hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_menuFocus(tester, "viewer-reveal-file").hasFocus, isTrue);
      final parent = tester.getRect(
        find.byKey(const Key("viewer-open-submenu")),
      );
      final first = tester.getRect(find.byKey(const Key("viewer-reveal-file")));
      expect(first.left, greaterThanOrEqualTo(parent.right));
      expect(first.top, lessThanOrEqualTo(parent.top));
      final last = tester.getRect(
        find.byKey(const Key("viewer-choose-application")),
      );
      expect(last.bottom, lessThanOrEqualTo(parent.bottom));
      expect(
        last.bottom,
        lessThan(tester.getTopLeft(find.byKey(const Key("more"))).dy),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(invoked.last, "open-default-application");
      expect(viewerNavigation, 0);
      await tester.tap(find.byKey(const Key("more")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("viewer-copy-submenu")));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("viewer-copy-image")), findsNothing);
      expect(find.byKey(const Key("viewer-copy-submenu")), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("viewer-copy-submenu")), findsNothing);
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key("more")))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await tester.tap(find.byKey(const Key("more")));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.byKey(const Key("more"))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key("more")));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_menuFocus(tester, "viewer-copy-submenu").hasFocus, isTrue);
      await tester.tapAt(const Offset(700, 100));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("viewer-copy-submenu")), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    "opening retains one request and retires failures for previous images",
    (tester) async {
      final platform = _PlatformActions();
      final selected = ValueNotifier("one");
      addTearDown(selected.dispose);
      late LibraryViewerOpenData actions;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryPlatformActionsProvider.overrideWithValue(platform),
          ],
          child: LocalizedTestApp(
            home: ValueListenableBuilder(
              valueListenable: selected,
              builder: (context, id, child) => LibraryViewerOpenActions(
                asset: reviewAsset(id),
                builder: (context, current) {
                  actions = current;
                  return Stack(
                    children: [if (current.notice != null) current.notice!],
                  );
                },
              ),
            ),
          ),
        ),
      );
      actions.chooseApplication!();
      await tester.pump();
      expect(platform.chosen, ["one.png"]);
      expect(actions.chooseApplication, isNull);
      expect(actions.openDefaultApplication, isNull);
      selected.value = "two";
      await tester.pump();
      platform.pending.completeError(StateError("Old source unavailable"));
      await tester.pumpAndSettle();
      expect(actions.notice, isNull);
      actions.openDefaultApplication!();
      await tester.pumpAndSettle();
      expect(platform.opened, ["two.png"]);
      expect(actions.notice, isNull);

      platform.pending = Completer<void>();
      actions.chooseApplication!();
      await tester.pump();
      platform.pending.completeError(StateError("Cannot open chooser"));
      await tester.pumpAndSettle();
      expect(actions.notice, isNotNull);
      platform.pending = Completer<void>();
      await tester.tap(find.byKey(const Key("viewer-open-application-retry")));
      await tester.pump();
      expect(platform.chosen, ["one.png", "two.png", "two.png"]);
      platform.pending.complete();
      await tester.pumpAndSettle();
      expect(actions.notice, isNull);
    },
  );
}

FocusNode _menuFocus(WidgetTester tester, String key) =>
    Focus.of(tester.element(find.byKey(Key(key))));

class _PlatformActions extends Fake implements LibraryPlatformActions {
  final opened = <String>[];
  final chosen = <String>[];
  var pending = Completer<void>();

  @override
  Future<void> openFileWithDefaultApplication(String path) async {
    opened.add(path);
  }

  @override
  Future<void> chooseApplicationForFile(String path) {
    chosen.add(path);
    return pending.future;
  }
}
