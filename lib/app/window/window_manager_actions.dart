import "dart:async";

import "package:flutter/foundation.dart";
import "package:window_manager/window_manager.dart";

import "ame_shutdown_coordinator.dart";
import "ame_window_actions.dart";
import "ame_window_fullscreen.dart";
import "ame_window_placement.dart";
import "ame_window_retirement.dart";

class WindowManagerActions implements AmeWindowActions, AmeFullscreenHost {
  WindowManagerActions(
    this._preferenceStore, {
    required this.window,
    required this._shutdownCoordinator,
    Duration maximumShutdownDuration = const Duration(seconds: 6),
    AmeWindowPlacement? initialNormalPlacement,
  }) : _shutdownTimeout = maximumShutdownDuration,
       _normalPlacement = initialNormalPlacement?.copyWith(isMaximized: false);

  final Window window;
  int get ownerHandle => window.nativeObject.address;

  final AmeWindowPreferenceStore _preferenceStore;
  final AmeShutdownCoordinator _shutdownCoordinator;
  final Duration _shutdownTimeout;
  final ValueNotifier<bool> _isMaximized = ValueNotifier(false);
  AmeWindowPlacement? _normalPlacement;
  Timer? _placementSaveDebounce;
  ListenerId? _listener;
  bool _isClosing = false;

  late final retirement = AmeWindowRetirement(
    shutdown: _shutdownCoordinator,
    hide: () async => window.hide(),
    destroy: _closeNativeWindow,
    onClosing: _beginClosing,
    onPreparationFailed: () => _isClosing = false,
    normalCloseTimeout: _shutdownTimeout,
  );

  @override
  late final fullscreen = AmeWindowFullscreen(
    setFullscreen: (enabled) async {
      window.isFullScreen = enabled;
    },
    readFullscreen: () async => window.isFullScreen,
    capturePlacement: _captureNormalPlacement,
  );

  @override
  ValueListenable<bool> get isMaximized => _isMaximized;

  Future<void> initialize() async {
    _listener = window.addListener(_onWindowEvent);
    _isMaximized.value = window.isMaximized;
    await _captureNormalPlacement();
  }

  @override
  Future<void> minimize() async => window.minimize();

  @override
  Future<void> toggleMaximize() async {
    if (_isClosing || fullscreen.protectsPlacement) return;
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      // Capture synchronously so preference I/O never delays a caption click.
      _runBackground(_captureNormalPlacement());
      window.maximize();
    }
    _synchronizeMaximized();
  }

  @override
  Future<void> close() => retirement.close();

  void _onWindowEvent(WindowEvent event) {
    if (event is WindowCloseRequestedEvent) {
      event.request.cancel();
      unawaited(close());
      return;
    }
    if (_isClosing) return;
    switch (event) {
      case WindowMaximizedEvent():
      case WindowRestoredEvent():
        _synchronizeMaximized();
      case WindowMinimizedEvent():
        _placementSaveDebounce?.cancel();
      case WindowMovedEvent():
      case WindowResizedEvent():
        _scheduleNormalPlacementSave();
      case WindowEnteredFullScreenEvent():
      case WindowExitedFullScreenEvent():
        _placementSaveDebounce?.cancel();
        fullscreen.synchronize(window.isFullScreen);
        _synchronizeMaximized();
      default:
        break;
    }
  }

  void _synchronizeMaximized() {
    if (fullscreen.protectsPlacement || window.isMinimized) return;
    final maximized = window.isMaximized;
    if (_isMaximized.value == maximized) return;
    _isMaximized.value = maximized;
    if (maximized) {
      _placementSaveDebounce?.cancel();
      final placement = _normalPlacement;
      if (placement != null) {
        _runBackground(
          _preferenceStore.saveWindowPlacement(
            placement.copyWith(isMaximized: true),
          ),
        );
      }
    } else {
      _scheduleNormalPlacementSave();
    }
  }

  void _detachListener() {
    if (_listener case final listener?) {
      window.removeListener(listener);
      _listener = null;
    }
  }

  Future<void> _closeNativeWindow() async {
    // The final native request must not re-enter our own close deferral.
    _detachListener();
    if (!window.close()) {
      throw StateError("Windows rejected the close request.");
    }
  }

  @override
  void dispose() {
    _placementSaveDebounce?.cancel();
    _detachListener();
    _isMaximized.dispose();
    fullscreen.dispose();
  }

  void _scheduleNormalPlacementSave() {
    if (_isClosing || fullscreen.protectsPlacement || _isMaximized.value) {
      return;
    }
    _placementSaveDebounce?.cancel();
    _placementSaveDebounce = Timer(
      const Duration(milliseconds: 250),
      () => _runBackground(_captureNormalPlacement()),
    );
  }

  void _beginClosing() {
    _isClosing = true;
    _placementSaveDebounce?.cancel();
  }

  void _runBackground(Future<void> operation) {
    unawaited(_ignoreFailure(operation));
  }

  Future<void> _ignoreFailure(Future<void> operation) async {
    try {
      await operation;
    } on Object {
      // UI preferences are best-effort and must not terminate the window.
    }
  }

  Future<void> _captureNormalPlacement() async {
    if (_isClosing ||
        fullscreen.protectsPlacement ||
        window.isMaximized ||
        window.isMinimized ||
        window.isFullScreen) {
      return;
    }
    final placement = readNormalPlacement(window);
    _normalPlacement = placement;
    await _preferenceStore.saveWindowPlacement(placement);
  }
}

AmeWindowPlacement readNormalPlacement(Window window) {
  final bounds = window.bounds;
  return AmeWindowPlacement(
    left: bounds.x,
    top: bounds.y,
    width: bounds.width,
    height: bounds.height,
    isMaximized: false,
  );
}
