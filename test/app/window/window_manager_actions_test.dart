import "dart:async";

import "package:cedarflake_ame/app/window/ame_shutdown_coordinator.dart";
import "package:cedarflake_ame/app/window/ame_window_actions.dart";
import "package:cedarflake_ame/app/window/ame_window_chrome.dart";
import "package:cedarflake_ame/app/window/ame_window_placement.dart";
import "package:cedarflake_ame/app/window/window_manager_actions.dart";
import "package:cedarflake_ame/app/window/window_manager_bootstrap.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:nativeapi/nativeapi.dart" as native;
import "package:window_manager/window_manager.dart";

import "../../support/localized_test_app.dart";

void main() {
  testWidgets("only the active toolbar supplies the native maximize bounds", (
    tester,
  ) async {
    final window = _FakeWindow();
    final actions = WindowManagerActions(
      _MemoryWindowPreferenceStore(),
      window: window,
      shutdownCoordinator: AmeShutdownCoordinator(),
    );
    addTearDown(actions.dispose);
    final active = ValueNotifier<int?>(0);
    addTearDown(active.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ameWindowActionsProvider.overrideWithValue(actions)],
        child: LocalizedTestApp(
          home: Scaffold(
            body: ValueListenableBuilder<int?>(
              valueListenable: active,
              builder: (context, index, _) => Column(
                children: [
                  for (var i = 0; i < 2; i++)
                    TickerMode(
                      enabled: index == i,
                      child: const AmeWindowCaptionControls(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final buttons = find.byKey(const Key("window-maximize"));
    for (final index in [0, 1, null, 1, 0]) {
      active.value = index;
      await tester.pump();
      expect(
        window.maximizeBounds,
        index == null ? Rect.zero : tester.getRect(buttons.at(index)),
      );
    }
  });

  test("restores normal bounds and maximized state while hidden", () async {
    final window = _FakeWindow();
    const placement = AmeWindowPlacement(
      left: 120,
      top: 80,
      width: 1440,
      height: 900,
      isMaximized: true,
    );

    final normalPlacement = prepareAmeWindowBeforeShow(
      window: window,
      restoredPlacement: placement,
      shouldMaximize: true,
    );

    expect(window.calls, ["bounds", "maximize"]);
    expect(window.titleBarStyle, TitleBarStyle.hidden);
    expect(window.minimumSize.toSize(), const Size(1100, 700));
    expect(normalPlacement.bounds, const Rect.fromLTWH(120, 80, 1440, 900));
    expect(normalPlacement.isMaximized, isFalse);
  });

  test("shows and focuses only after the first rasterized frame", () async {
    final window = _FakeWindow();
    final firstFrame = Completer<void>();

    final showing = showAmeWindowAfterFirstFrame(
      window: window,
      firstFrameRasterized: firstFrame.future,
    );
    await Future<void>.delayed(Duration.zero);

    expect(window.calls, isEmpty);
    firstFrame.complete();
    await showing;
    expect(window.calls, ["show", "focus"]);
  });

  test(
    "shows the mounted shell when first-frame reporting times out",
    () async {
      final window = _FakeWindow();
      final firstFrame = Completer<void>();

      await showAmeWindowAfterFirstFrame(
        window: window,
        firstFrameRasterized: firstFrame.future,
        firstFrameTimeout: Duration.zero,
      );

      expect(window.calls, ["show", "focus"]);
    },
  );

  test(
    "close destroys the window after the bounded shutdown timeout",
    () async {
      final coordinator = AmeShutdownCoordinator();
      final shutdownBlocker = Completer<void>();
      coordinator.register(() => shutdownBlocker.future);
      final window = _FakeWindow();
      final actions = WindowManagerActions(
        _MemoryWindowPreferenceStore(),
        window: window,
        shutdownCoordinator: coordinator,
        maximumShutdownDuration: const Duration(milliseconds: 1),
      );

      await Future.wait([actions.close(), actions.close()]);

      expect(window.calls, ["hide", "close"]);
      shutdownBlocker.complete();
    },
  );

  test(
    "native and caption close drain once before releasing the listener",
    () async {
      final coordinator = AmeShutdownCoordinator();
      final shutdownBlocker = Completer<void>();
      coordinator.register(() => shutdownBlocker.future);
      final window = _FakeWindow();
      final actions = WindowManagerActions(
        _MemoryWindowPreferenceStore(),
        window: window,
        shutdownCoordinator: coordinator,
        maximumShutdownDuration: const Duration(seconds: 1),
      );

      await actions.initialize();
      final request = _CloseRequest();
      await window.listener!(
        WindowCloseRequestedEvent(windowId: 1, request: request),
      );
      expect(request.cancelled, isTrue);
      final close = actions.close();
      await Future<void>.delayed(Duration.zero);

      expect(window.calls, ["hide"]);
      shutdownBlocker.complete();
      await close;
      expect(window.calls, ["hide", "detach", "close"]);
      expect(window.listener, isNull);
      actions.dispose();
    },
  );
}

class _CloseRequest extends Fake implements EventRequest {
  var cancelled = false;

  @override
  bool cancel() => cancelled = true;
}

class _MemoryWindowPreferenceStore implements AmeWindowPreferenceStore {
  @override
  Future<AmeWindowPlacement?> loadWindowPlacement() async => null;

  @override
  Future<void> saveWindowPlacement(AmeWindowPlacement placement) async {}
}

class _FakeWindow extends Fake implements Window {
  final calls = <String>[];
  Rect maximizeBounds = Rect.zero;

  @override
  bool setMaximizeButtonBounds(native.Rectangle bounds) {
    maximizeBounds = bounds.toRect();
    return true;
  }

  FutureOr<void> Function(WindowEvent)? listener;

  @override
  ListenerId addListener(FutureOr<void> Function(WindowEvent) callback) {
    listener = callback;
    return 1;
  }

  @override
  bool removeListener(ListenerId listenerId) {
    calls.add("detach");
    listener = null;
    return true;
  }

  @override
  bool isMaximized = false;

  @override
  bool isMinimized = false;

  @override
  bool isFullScreen = false;

  @override
  String title = "";

  @override
  TitleBarStyle titleBarStyle = TitleBarStyle.normal;

  @override
  late native.Size minimumSize;

  native.Rectangle _bounds = const Rect.fromLTWH(10, 10, 1280, 720).toNative();

  @override
  native.Rectangle get bounds => _bounds;

  @override
  set bounds(native.Rectangle value) {
    calls.add("bounds");
    _bounds = value;
  }

  @override
  void maximize() {
    isMaximized = true;
    calls.add("maximize");
    _bounds = const Rect.fromLTWH(0, 0, 1920, 1080).toNative();
  }

  @override
  bool isVisible = false;

  @override
  void show() {
    isVisible = true;
    calls.add("show");
  }

  @override
  void focus() => calls.add("focus");

  @override
  void hide() => calls.add("hide");

  @override
  bool close() {
    calls.add("close");
    return true;
  }
}
