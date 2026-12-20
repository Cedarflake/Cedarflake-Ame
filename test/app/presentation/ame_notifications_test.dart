import "package:cedarflake_ame/app/messages/ame_message.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/app/presentation/ame_notifications.dart";
import "package:cedarflake_ame/app/presentation/ame_theme.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../support/application_test_bindings.dart";
import "../../support/localized_test_app.dart";

void main() {
  testWidgets("resolved history retains its message without recovery actions", (
    tester,
  ) async {
    final resolved = _notification(
      isUnread: false,
      dedupeKey: "root-a:1",
      actionLabel: "更新图库",
      elapsedStartedAt: DateTime.now().subtract(const Duration(minutes: 3)),
    ).copyWith(isActive: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides(),
        child: LocalizedTestApp(
          theme: buildAmeTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAmeNotificationDetails(
                context,
                resolved,
                onAction: (_) => fail("Resolved history invoked an action"),
              ),
              child: const Text("打开详情"),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("打开详情"));
    await tester.pumpAndSettle();
    expect(find.textContaining("已持续"), findsNothing);
    expect(find.text("更新图库"), findsNothing);
    expect(find.text(resolved.message.resolve(testChinese)), findsOneWidget);
  });

  testWidgets(
    "notification history keeps its heading visible while reaching the oldest entry",
    (tester) async {
      final notifications = [
        for (var index = 0; index < 18; index += 1)
          _notification(
            id: "notification-$index",
            title: "一个很长的通知标题用于确认内容较长时仍然能够选择通知 $index",
            message: "一个同样很长的通知说明用于确认滚动到列表末尾后依然可以打开这条通知。",
            isUnread: index == 0,
          ),
      ];
      AmeNotificationEntry? selected;

      await tester.pumpWidget(
        LocalizedTestApp(
          theme: buildAmeTheme(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: AmeNotificationHistoryButton(
                state: AmeNotificationState(history: notifications),
                onOpened: () {},
                onSelected: (entry) => selected = entry,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key("notification-history-button")));
      await tester.pumpAndSettle();

      final heading = find.text(testChinese.notifications);
      final headingBefore = tester.getRect(heading);
      final firstItem = find.byKey(
        Key("notification-history-item-${notifications.first.id}"),
      );
      final lastItem = find.byKey(
        Key("notification-history-item-${notifications.last.id}"),
      );
      expect(firstItem.hitTestable(), findsOneWidget);
      expect(lastItem.hitTestable(), findsNothing);

      await tester.ensureVisible(lastItem);
      await tester.pumpAndSettle();
      expect(firstItem.hitTestable(), findsNothing);
      expect(lastItem.hitTestable(), findsOneWidget);
      expect(tester.getRect(heading), headingBefore);
      await tester.tap(lastItem);
      await tester.pumpAndSettle();
      expect(selected, notifications.last);
      expect(lastItem, findsNothing);
    },
  );

  testWidgets(
    "persistent notification surface exposes action and acknowledgement",
    (tester) async {
      AmeNotificationEntry? action;
      String? dismissed;
      final notification = _notification(
        isUnread: true,
        isPersistent: true,
        actionLabel: "立即核对",
      );

      await tester.pumpWidget(
        LocalizedTestApp(
          theme: buildAmeTheme(),
          home: Scaffold(
            body: AmeNotificationSurface(
              notification: notification,
              onAction: (value) => action = value,
              onDismiss: (value) => dismissed = value,
            ),
          ),
        ),
      );

      expect(
        find.text(notification.title.resolve(testChinese)),
        findsOneWidget,
      );
      expect(
        find.text(notification.message.resolve(testChinese)),
        findsOneWidget,
      );
      expect(
        find.text(notification.detail!.resolve(testChinese)),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key("notification-primary-action")));
      expect(action, notification);
      await tester.tap(find.byKey(const Key("notification-dismiss-button")));
      expect(dismissed, notification.id);
    },
  );

  testWidgets("transient notification dismisses after the bounded duration", (
    tester,
  ) async {
    String? dismissed;
    final notification = _notification(isUnread: true);

    await tester.pumpWidget(
      LocalizedTestApp(
        theme: buildAmeTheme(),
        home: Scaffold(
          body: AmeNotificationSurface(
            notification: notification,
            onAction: (_) {},
            onDismiss: (value) => dismissed = value,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 4));
    expect(dismissed, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(dismissed, notification.id);
  });

  testWidgets("notification details calculate elapsed time when opened", (
    tester,
  ) async {
    final container = ProviderContainer(overrides: applicationTestOverrides());
    addTearDown(container.dispose);
    container
        .read(ameNotificationControllerProvider.notifier)
        .publish(
          AmeNotificationDraft(
            title: AmeRawMessage("更新受阻"),
            message: AmeRawMessage("无法访问目录"),
            severity: AmeNotificationSeverity.warning,
            elapsedStartedAt: DateTime.now().subtract(
              const Duration(minutes: 2, seconds: 3),
            ),
          ),
        );
    final notification = container
        .read(ameNotificationControllerProvider)
        .history
        .single;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: LocalizedTestApp(
          theme: buildAmeTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAmeNotificationDetails(
                context,
                notification,
                onAction: (_) {},
              ),
              child: const Text("打开详情"),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text("打开详情"));
    await tester.pumpAndSettle();

    expect(find.textContaining("已持续 2 分"), findsOneWidget);
  });
}

AmeNotificationEntry _notification({
  required bool isUnread,
  String id = "notification-1",
  String title = "“Documents”需要重新核对",
  String message = "部分文件变化尚未核对，当前仍显示上次确认的图库内容。",
  bool isPersistent = false,
  String? actionLabel,
  String? dedupeKey,
  DateTime? elapsedStartedAt,
}) {
  return AmeNotificationEntry(
    id: id,
    title: AmeRawMessage(title),
    message: AmeRawMessage(message),
    detail: AmeRawMessage("3 项等待重试"),
    elapsedStartedAt: elapsedStartedAt,
    sourcePath: r"C:\Users\Example\Documents",
    technicalCode: "watcher_failed",
    actionId: actionLabel == null ? null : "library.reconcileRoot",
    actionLabel: actionLabel == null ? null : AmeRawMessage(actionLabel),
    actionContext: actionLabel == null ? null : r"C:\Users\Example\Documents",
    severity: AmeNotificationSeverity.warning,
    occurredAt: DateTime.utc(2026, 8, 20, 10),
    isUnread: isUnread,
    isActive: isPersistent,
    isPersistent: isPersistent,
    dedupeKey: dedupeKey,
  );
}
