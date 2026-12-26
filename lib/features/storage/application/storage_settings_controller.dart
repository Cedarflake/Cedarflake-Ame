import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/storage_models.dart";
import "catalog_reclamation_controller.dart";
import "ports/storage_settings_gateway.dart";
import "preview_cleanup_controller.dart";

/// Keeps the settings save, cleanup and reclamation lifetimes separate while
/// publishing all storage measurements through the ordered catalog snapshots.
class StorageSettingsController extends ChangeNotifier {
  StorageSettingsController(this._gateway)
    : catalog = CatalogReclamationController(gateway: _gateway) {
    previews = PreviewCleanupController(_gateway, _afterCleanup);
    catalog.addListener(notifyListeners);
    previews.addListener(notifyListeners);
  }

  final StorageSettingsGateway _gateway;
  final CatalogReclamationController catalog;
  late final PreviewCleanupController previews;
  CatalogReclamationSnapshotRequest? _read;
  Object? _settingsError;
  Object? _refreshError;
  bool _saving = false;
  bool _disposed = false;

  StorageStatusModel? get status => catalog.state.storageStatus;
  bool get saving => _saving;
  Object? get settingsError => _settingsError;
  Object? get cleanupError => previews.error ?? _refreshError;

  Future<void> load() => _load(_SnapshotPurpose.settings);

  Future<void> rootsChanged() =>
      status == null ? load() : _load(_SnapshotPurpose.roots);

  void cleanPreviews([RetiredPreviewRootModel? retired]) {
    final current = status;
    if (_disposed || _saving || current == null || previews.active) return;
    if (retired != null &&
        !current.retiredPreviewRoots.any(
          (root) => root.previewRoot == retired.previewRoot,
        )) {
      return;
    }
    _refreshError = null;
    previews.start(retired);
  }

  Future<void> _afterCleanup() => _load(_SnapshotPurpose.cleanup);

  Future<void> _load(_SnapshotPurpose purpose) async {
    if (_disposed) return;
    final request = _read = catalog.beginStorageSnapshot();
    final cleanup = previews.update;
    if (purpose == _SnapshotPurpose.settings && _settingsError != null) {
      _settingsError = null;
      notifyListeners();
    }
    try {
      final status = await _gateway.load();
      if (_read == request) catalog.acceptStorageSnapshot(request, status);
    } on Object catch (error) {
      if (_read != request) return;
      switch (purpose) {
        case _SnapshotPurpose.settings:
          _settingsError = error;
          notifyListeners();
        case _SnapshotPurpose.roots:
          catalog.failStorageSnapshot(request, error);
        case _SnapshotPurpose.cleanup:
          if (identical(previews.update, cleanup)) {
            _refreshError = error;
            notifyListeners();
          }
      }
    }
  }

  Future<void> save({
    String? catalogDirectory,
    String? previewDirectory,
    BigInt? previewBudgetBytes,
  }) async {
    final current = status;
    if (_disposed || _saving || current == null) return;
    _saving = true;
    _settingsError = null;
    final request = catalog.beginConfigurationSave();
    notifyListeners();
    final StorageStatusModel updated;
    try {
      updated = await _gateway.update(
        catalogDirectory: catalogDirectory,
        previewCacheDirectory: previewDirectory,
        previewBudgetBytes: previewBudgetBytes ?? current.previewBudgetBytes,
      );
    } on Object catch (error) {
      if (_disposed) return;
      _saving = false;
      _settingsError = error;
      notifyListeners();
      return;
    }
    if (_disposed) return;
    _saving = false;
    await catalog.completeConfigurationSave(request, updated);
  }

  @override
  void dispose() {
    _disposed = true;
    _read = null;
    previews.dispose();
    catalog.dispose();
    super.dispose();
  }
}

enum _SnapshotPurpose { settings, roots, cleanup }
