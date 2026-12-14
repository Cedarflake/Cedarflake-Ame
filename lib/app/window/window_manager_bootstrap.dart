import "dart:async";

import "package:flutter/widgets.dart";
import "package:nativeapi/nativeapi.dart" show DisplayManager;
import "package:window_manager/window_manager.dart";

import "ame_shutdown_coordinator.dart";
import "ame_window_placement.dart";
import "window_manager_actions.dart";

Future<WindowManagerActions> initializeAmeWindow(
  AmeWindowPreferenceStore preferenceStore,
  AmeShutdownCoordinator shutdownCoordinator,
) async {
  final window = WindowManager.instance.getCurrent();
  if (window == null) throw StateError("The Windows runner has no window.");
  AmeWindowPlacement? savedPlacement;
  try {
    savedPlacement = await preferenceStore.loadWindowPlacement();
  } on Object {
    savedPlacement = null;
  }
  final visibleBounds = _loadVisibleScreenBounds();
  final minimumSize = resolveAmeMinimumWindowSize(
    savedPlacement,
    visibleScreenBounds: visibleBounds,
  );
  final restoredPlacement = normalizeAmeWindowPlacement(
    savedPlacement,
    visibleScreenBounds: visibleBounds,
    minimumSize: minimumSize,
  );
  final initialNormalPlacement = prepareAmeWindowBeforeShow(
    window: window,
    restoredPlacement: restoredPlacement,
    shouldMaximize: savedPlacement?.isMaximized ?? false,
    minimumSize: minimumSize,
  );
  final actions = WindowManagerActions(
    preferenceStore,
    window: window,
    shutdownCoordinator: shutdownCoordinator,
    initialNormalPlacement: initialNormalPlacement,
  );
  await actions.initialize();
  return actions;
}

@visibleForTesting
AmeWindowPlacement prepareAmeWindowBeforeShow({
  required Window window,
  required AmeWindowPlacement? restoredPlacement,
  required bool shouldMaximize,
  Size minimumSize = ameMinimumWindowSize,
}) {
  window.title = "Cedarflake Ame";
  window.titleBarStyle = TitleBarStyle.hidden;
  window.minimumSize = minimumSize.toNative();
  if (restoredPlacement != null) {
    window.bounds = restoredPlacement.bounds.toNative();
  }
  final placement = readNormalPlacement(window);
  if (shouldMaximize) window.maximize();
  return placement;
}

Future<void> showAmeWindowAfterFirstFrame({
  required Window window,
  Future<void>? firstFrameRasterized,
  Duration firstFrameTimeout = const Duration(seconds: 5),
}) async {
  try {
    await (firstFrameRasterized ??
            WidgetsBinding.instance.waitUntilFirstFrameRasterized)
        .timeout(firstFrameTimeout);
  } on Object {
    // Showing the mounted shell is safer than leaving a failed renderer invisible.
  }
  if (!window.isVisible) window.show();
  window.focus();
}

List<Rect> _loadVisibleScreenBounds() {
  try {
    final displays = DisplayManager.instance.getAll();
    try {
      final bounds = <Rect>[];
      for (final display in displays) {
        final area = display.workArea.toRect();
        if (area.isEmpty || !area.isFinite) continue;
        if (display.isPrimary) {
          bounds.insert(0, area);
        } else {
          bounds.add(area);
        }
      }
      return bounds;
    } finally {
      for (final display in displays) {
        display.dispose();
      }
    }
  } on Object {
    return const [];
  }
}
