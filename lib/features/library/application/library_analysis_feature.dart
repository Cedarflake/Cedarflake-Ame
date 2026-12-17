import "package:flutter/foundation.dart";
import "../domain/library_analysis_settings.dart";
import "../domain/library_model_installation.dart";
import "../domain/library_photo_index.dart";
import "library_analysis_control.dart";
import "library_model_installation.dart";

class LibraryAnalysisFeatureControl extends ChangeNotifier
    implements LibraryAnalysisControl {
  LibraryAnalysisFeatureControl({
    required this.feature,
    required this._inventory,
    required this._enabled,
    required this._available,
    required this._update,
    required this._setup,
    required this._transfer,
  });
  final LibraryAnalysisFeature feature;
  final Future<LibraryAnalysisInventory> Function() _inventory;
  final bool Function() _enabled;
  final bool Function() _available;
  final Future<void> Function(LibraryAnalysisChange) _update;
  final Future<void> Function() _setup;
  final LibraryModelInstallation? _transfer;
  LibraryIndexProgress _status = const LibraryIndexProgress(
    LibraryIndexStage.off,
  );
  bool _failedSetup = false;
  bool _changing = false;
  bool _disposed = false;
  int _generation = 0;

  bool get _otherTransfer {
    final model = _transfer;
    return model != null &&
        model.busy &&
        model.target != null &&
        model.target != feature;
  }

  @override
  bool get checked =>
      !_changing && !_otherTransfer && (_available() || _failedSetup);
  @override
  bool get automatic => _enabled();
  @override
  LibraryIndexProgress get status {
    final model = _transfer;
    if (model == null || !model.busy || _otherTransfer) return _status;
    if (model.stage == LibraryModelInstallationStage.stopping) {
      return _status.at(LibraryIndexStage.stopping);
    }
    if (model.stage != LibraryModelInstallationStage.downloading) {
      return _status.at(LibraryIndexStage.preparing);
    }
    return LibraryIndexProgress(
      LibraryIndexStage.downloading,
      downloaded: model.progress?.completedBytes ?? 0,
      packageSize: model.progress?.totalBytes ?? 0,
    );
  }

  void setupFailed() {
    _failedSetup = true;
    _status = _status.at(LibraryIndexStage.failed);
    notifyListeners();
  }

  void refreshModel() {
    if (_failedSetup && _available()) {
      _failedSetup = false;
      _status = _status.at(LibraryIndexStage.off);
    }
    notifyListeners();
  }

  Future<void> _read() async {
    final generation = ++_generation;
    try {
      final snapshot = await _inventory();
      if (_disposed || generation != _generation) return;
      _status = LibraryIndexProgress(
        _failedSetup
            ? LibraryIndexStage.failed
            : automatic
            ? LibraryIndexStage.finished
            : LibraryIndexStage.off,
        hasRecords: snapshot.hasRecords,
        completed: snapshot.count,
      );
    } on Object {
      if (_disposed || generation != _generation) return;
      _status = _status.at(LibraryIndexStage.failed);
    }
    notifyListeners();
  }

  @override
  Future<void> inspect() async {
    if (_changing || _disposed) return;
    await _read();
  }

  @override
  Future<void> enable({bool retry = false}) =>
      _change(LibraryAnalysisChange.enable);
  @override
  Future<void> disable({bool clear = false}) => _change(
    clear ? LibraryAnalysisChange.clear : LibraryAnalysisChange.disable,
  );
  Future<void> _change(LibraryAnalysisChange change) async {
    if (_disposed || _changing || (_transfer?.busy ?? false)) return;
    if (_failedSetup && change == LibraryAnalysisChange.enable) {
      await _setup();
      return;
    }
    _generation++;
    _changing = true;
    _status = _status.at(
      change == LibraryAnalysisChange.enable
          ? LibraryIndexStage.preparing
          : LibraryIndexStage.stopping,
    );
    notifyListeners();
    try {
      await _update(change);
      if (_disposed) return;
      _status = change == LibraryAnalysisChange.clear
          ? const LibraryIndexProgress(LibraryIndexStage.off)
          : _status.at(
              automatic ? LibraryIndexStage.finished : LibraryIndexStage.off,
            );
    } on Object {
      _status = _status.at(LibraryIndexStage.failed);
    } finally {
      _changing = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
