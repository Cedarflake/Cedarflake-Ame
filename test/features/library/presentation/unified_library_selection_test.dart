import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/presentation/ame_menu.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "support/library_screen_fixture.dart";
import "../support/library_organization_fixture.dart";

import "../../../support/application_test_bindings.dart";

void main() {
  testWidgets("catalog refresh preserves explicit selection mode", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: applicationTestOverrides([
        initialLibraryStateProvider.overrideWithValue(
          populatedScreenState(totalItems: 1),
        ),
        libraryControllerProvider.overrideWith(_RefreshingLibrary.new),
      ]),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const AmeApp()),
    );
    await tester.pumpAndSettle();
    final library =
        container.read(libraryControllerProvider.notifier)
            as _RefreshingLibrary;
    await tester.tap(find.byKey(const Key("library-select-button")));
    await tester.pump();
    library.publishRevision();
    await tester.pump();
    expect(find.text("已选择 0 个项目"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("select-location-1")));
    await tester.pump();
    library.publishRevision();
    await tester.pump();
    expect(find.text("已选择 1 个项目"), findsOneWidget);
    await tester.tap(find.byKey(const Key("library-cancel-selection")));
    await tester.pump();
    library.publishRevision();
    await tester.pump();
    expect(find.byKey(const Key("library-selection-toolbar")), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text("已选择 1 个项目"), findsOneWidget);
    library.publishRevision();
    await tester.pump();
    expect(find.byKey(const Key("library-selection-toolbar")), findsNothing);
  });

  testWidgets(
    "Escape leaves pointer selection after a dialog lost gallery focus",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(
              populatedScreenState(totalItems: 1),
            ),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pumpAndSettle();
      FocusManager.instance.rootScope.requestFocus();
      await tester.pump();
      const start = Key("library-select-button");
      await tester.tap(find.byKey(start));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key("library-selection-toolbar")),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(start), findsOneWidget);
      expect(find.byKey(const Key("library-selection-toolbar")), findsNothing);
    },
  );

  testWidgets("keyboard select all uses the complete query", (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(
            populatedScreenState(totalItems: 79013),
          ),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(find.text("已选择 79,013 个项目"), findsOneWidget);
  });

  testWidgets("reveals a checkbox on hover and keeps selection visible", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = populatedScreenState(
      totalItems: 1,
      assetWidth: 1,
      assetHeight: 1000,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(state),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    final tile = find.byKey(const ValueKey("location-1"));
    final checkbox = find.byKey(const ValueKey("select-location-1"));
    expect(checkbox, findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(tile));
    await tester.pump();
    expect(checkbox, findsOneWidget);
    final tileRect = tester.getRect(tile);
    final checkboxRect = tester.getRect(checkbox);
    expect(checkboxRect.left, greaterThanOrEqualTo(tileRect.left));
    expect(checkboxRect.right, lessThanOrEqualTo(tileRect.right));
    expect(checkboxRect.top, greaterThanOrEqualTo(tileRect.top));
    expect(checkboxRect.bottom, lessThanOrEqualTo(tileRect.bottom));

    await tester.tap(checkbox);
    await tester.pump();
    expect(find.byKey(const Key("library-selection-toolbar")), findsOneWidget);
    expect(find.text("已选择 1 个项目"), findsOneWidget);
    expect(find.text("查看"), findsNothing);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(checkbox, findsOneWidget);

    await tester.tap(checkbox);
    await tester.pump();
    expect(find.byKey(const Key("library-selection-toolbar")), findsNothing);
    expect(find.text("已选择 1 个项目"), findsNothing);
    expect(find.byKey(const Key("library-browsing-toolbar")), findsOneWidget);
  });

  testWidgets(
    "opens the photo context menu with organization actions on secondary click",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            libraryOrganizationProvider.overrideWithValue(
              OrganizationServiceFixture(),
            ),
            initialLibraryStateProvider.overrideWithValue(
              populatedScreenState(totalItems: 1),
            ),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey("location-1")),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      expect(find.text("打开"), findsOneWidget);
      expect(find.text("查看信息"), findsOneWidget);
      expect(find.text("复制路径"), findsOneWidget);
      expect(find.text("在文件资源管理器中打开"), findsOneWidget);
      expect(find.text("复制到文件夹"), findsOneWidget);
      expect(find.text("移动到文件夹"), findsOneWidget);
      expect(find.text("重命名"), findsOneWidget);
      expect(find.text("删除"), findsOneWidget);
      expect(find.text("加入收藏夹"), findsOneWidget);
      expect(find.text("加入相册"), findsOneWidget);
    },
  );

  testWidgets("select all covers the complete query instead of loaded tiles", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(
            populatedScreenState(totalItems: 79013),
          ),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key("library-more-menu")));
    await tester.pumpAndSettle();
    expect(find.text("不选择任何项目"), findsNothing);
    final selectAllMenuItem = find.ancestor(
      of: find.text("全选"),
      matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
    );
    final shortcutFinder = find.text("Ctrl+A");
    final shortcut = tester.widget<Text>(shortcutFinder);
    expect(shortcut.softWrap, isFalse);
    expect(shortcut.overflow, isNull);
    expect(
      tester.getRect(shortcutFinder).right,
      lessThanOrEqualTo(tester.getRect(selectAllMenuItem).right),
    );
    expect(
      tester.view.physicalSize.width - tester.getRect(selectAllMenuItem).right,
      closeTo(AmeMenuMetrics.viewportPadding, 1),
    );
    final moreButtonCenter = tester.getCenter(
      find.byKey(const Key("library-more-menu")),
    );
    await tester.tapAt(moreButtonCenter);
    await tester.pumpAndSettle();
    expect(find.text("全选"), findsNothing);

    await tester.tap(find.byKey(const Key("library-more-menu")));
    await tester.pumpAndSettle();
    await tester.tap(find.text("全选"));
    await tester.pumpAndSettle();

    expect(find.text("已选择 79,013 个项目"), findsOneWidget);
    expect(find.byKey(const Key("library-cancel-selection")), findsOneWidget);
  });
}

class _RefreshingLibrary extends LibraryController {
  void publishRevision() {
    state = state.copyWith(
      catalogRevision: state.catalogRevision! + BigInt.one,
    );
  }
}
