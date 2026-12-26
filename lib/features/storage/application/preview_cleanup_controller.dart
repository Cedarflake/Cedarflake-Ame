import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/storage_models.dart";
import "ports/storage_settings_gateway.dart";

/// Owns one cleanup stream. A cancellation reply can arrive after the terminal
/// event, or even after a different directory has started cleaning.
class PreviewCleanupController extends ChangeNotifier {
  PreviewCleanupController(this._gateway, this._refreshUsage);

  final StorageSettingsGateway _gateway;
  final Future<void> Function() _refreshUsage;
  StreamSubscription<PreviewCleanupUpdate>? _subscription;
  String? _activeId;
  bool _disposed = false;
  static int _sequence = 0;

  PreviewCleanupUpdate? _update;
  RetiredPreviewRootModel? _target;
  bool _cancelling = false;
  bool _alreadyFinished = false;
  Object? _error;

  PreviewCleanupUpdate? get update => _update;
  RetiredPreviewRootModel? get target => _target;
  bool get active => _update?.isActive ?? false;
  bool get cancelling => _cancelling;
  bool get alreadyFinished => _alreadyFinished;
  Object? get error => _error;

  void start(RetiredPreviewRootModel? target) {
    if (_disposed || active) return;
    _detach();
    final id =
        "preview-cleanup-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}";
    _activeId = id;
    _target = target;
    _update = PreviewCleanupUpdate.started(id);
    _clearNotice();
    notifyListeners();
    if (_activeId != id) return;
    try {
      final events = target == null
          ? _gateway.clearPreviews(operationId: id)
          : _gateway.clearRetiredPreviews(
              previewRoot: target.previewRoot,
              operationId: id,
            );
      final subscription = events.listen(
        (event) => _receive(id, event),
        onError: (Object error) => _failed(id, error),
        onDone: () => _ended(id),
      );
      if (_activeId == id) {
        _subscription = subscription;
      } else {
        unawaited(subscription.cancel());
      }
    } on Object catch (error) {
      _failed(id, error);
      _ended(id);
    }
  }

  void _receive(String id, PreviewCleanupUpdate event) {
    if (id != _activeId || event.operationId != id) return;
    _update = event;
    _clearNotice();
    if (event.isTerminal) {
      _cancelling = false;
      _detach();
    }
    notifyListeners();
    if (event.isTerminal && identical(_update, event)) {
      unawaited(_refreshUsage());
    }
  }

  void _failed(String id, Object? error) {
    if (_activeId != id) return;
    _cancelling = false;
    _alreadyFinished = false;
    _error = error;
    _update = _update!.failed();
    notifyListeners();
  }

  void _ended(String id) {
    if (_activeId != id) return;
    if (active) _failed(id, null);
    if (_activeId == id) {
      _activeId = null;
      _subscription = null;
    }
  }

  Future<void> cancel() async {
    final id = _activeId;
    if (id == null || !active || _cancelling) return;
    _cancelling = true;
    _clearNotice();
    notifyListeners();
    try {
      final accepted = await _gateway.cancelPreviewCleanup(operationId: id);
      if (_activeId != id || !active || accepted) return;
      _alreadyFinished = true;
    } on Object catch (error) {
      if (_activeId != id || !active) return;
      _error = error;
    }
    _cancelling = false;
    notifyListeners();
  }

  void _clearNotice() {
    _error = null;
    _alreadyFinished = false;
  }

  void _detach() {
    _activeId = null;
    final subscription = _subscription;
    _subscription = null;
    unawaited(subscription?.cancel());
  }

  Future<void> _cancelOnDispose(String id) async {
    try {
      await _gateway.cancelPreviewCleanup(operationId: id);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: "storage",
          context: ErrorDescription(
            "while stopping preview cleanup on disposal",
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final id = _activeId;
    _detach();
    if (id != null && active && !_cancelling) {
      unawaited(_cancelOnDispose(id));
    }
    super.dispose();
  }
}
