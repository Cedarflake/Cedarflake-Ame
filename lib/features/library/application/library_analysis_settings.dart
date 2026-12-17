import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_analysis_settings.dart";
import "../domain/library_model_installation.dart";
import "library_analysis_feature.dart";
import "library_classification_configuration.dart";
import "library_classification_lifecycle.dart";
import "library_exact_analysis_scheduler.dart";
import "library_model_activation.dart";
import "library_model_installation.dart";
import "library_similar_analysis_scheduler.dart";
import "ports/library_analysis_service.dart";

final libraryAnalysisSettingsProvider = Provider<LibraryAnalysisSettings?>(
  (_) => null,
);

final libraryAnalysisEventProvider = Provider<LibraryAnalysisEvent?>((ref) {
  final owner = ref.watch(libraryAnalysisSettingsProvider);
  if (owner == null) return null;
  owner.addListener(ref.invalidateSelf);
  ref.onDispose(() => owner.removeListener(ref.invalidateSelf));
  return owner.event;
});

/// Retires work before changing authority. Reading a result count never stops a worker.
class LibraryAnalysisSettings extends ChangeNotifier {
  LibraryAnalysisSettings({
    required this._service,
    required Set<LibraryAnalysisFeature> enabled,
    required this._exact,
    required this._similar,
    required this._lifecycle,
    required this._configuration,
    required this.installation,
  }) : _enabled = {...enabled} {
    _exact.setPaused(!enabled.contains(LibraryAnalysisFeature.exact));
    _similar.setAutomatic(enabled.contains(LibraryAnalysisFeature.similar));
    for (final kind in LibraryAnalysisFeature.values) {
      _tools[kind] = LibraryAnalysisFeatureControl(
        feature: kind,
        inventory: () => _service.inventory(kind),
        enabled: () => isActive(kind),
        available: () => !kind.usesModel || _installed != null,
        update: (change) => _update(kind, change),
        setup: initialize,
        transfer: kind.usesModel ? installation : null,
      );
    }
    installation.addListener(_modelChanged);
  }
  final LibraryAnalysisService _service;
  final Set<LibraryAnalysisFeature> _enabled;
  final LibraryExactAnalysisScheduler _exact;
  final LibrarySimilarAnalysisScheduler _similar;
  final LibraryClassificationLifecycle _lifecycle;
  final LibraryClassificationConfiguration _configuration;
  final LibraryModelInstallation installation;
  final _tools = <LibraryAnalysisFeature, LibraryAnalysisFeatureControl>{};
  Future<void> _tail = Future.value();
  bool _closed = false;
  bool? _installed;
  int _sequence = 0;
  LibraryAnalysisEvent? event;

  LibraryAnalysisFeatureControl operator [](LibraryAnalysisFeature kind) =>
      _tools[kind]!;
  bool get needsModel => _installed == false;
  bool isActive(LibraryAnalysisFeature kind) =>
      _enabled.contains(kind) && (!kind.usesModel || _installed == true);

  Future<void> initialize() async {
    if (_closed || _installed == true) return;
    try {
      final setup = await _configuration.loadNavigation();
      if (_closed || _installed == true) return;
      _installed = setup.installationSelected;
      _modelsChanged();
    } on Object {
      if (!_closed && _installed == null) {
        for (final tool in _tools.values.where((t) => t.feature.usesModel)) {
          tool.setupFailed();
        }
      }
    }
  }

  void _modelChanged() {
    if (installation.stage == LibraryModelInstallationStage.enabled) {
      _installed = true;
    }
    _modelsChanged();
  }

  void _modelsChanged() {
    for (final tool in _tools.values.where((t) => t.feature.usesModel)) {
      tool.refreshModel();
    }
  }

  Future<void> download(LibraryAnalysisFeature kind) {
    if (!kind.usesModel || _closed || !installation.canStart) {
      return Future.value();
    }
    return installation.start(
      activateLibraryModel(_configuration),
      target: kind,
      beforePrepare: () => _queue(() async {
        _installed ??=
            (await _configuration.loadNavigation()).installationSelected;
        if (_installed == true) return;
        // Recovery reads the persisted switches before resuming a portable download.
        // Publish the choice before native preparation can create a resumable intent.
        final other = kind == LibraryAnalysisFeature.smart
            ? LibraryAnalysisFeature.search
            : LibraryAnalysisFeature.smart;
        await _lifecycle.changeConfiguration(() async {
          await _service.change(other, LibraryAnalysisChange.disable);
          _enabled.remove(other);
          await _service.change(kind, LibraryAnalysisChange.enable);
          _enabled.add(kind);
        });
      }),
    );
  }

  Future<void> _queue(Future<void> Function() change) {
    final next = _tail.then((_) {
      if (_closed) throw StateError("Analysis settings are closed");
      return change();
    });
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> _update(
    LibraryAnalysisFeature kind,
    LibraryAnalysisChange change,
  ) => _queue(() async {
    final enabled = change == LibraryAnalysisChange.enable;
    var previous = _enabled.contains(kind);
    bool saved = false;
    Future<void> save() async {
      try {
        await _service.change(kind, change);
      } on Object {
        // The search index has separate storage. Its clear can fail after
        // the catalog has already stopped automatic publication.
        if (kind == LibraryAnalysisFeature.search &&
            change == LibraryAnalysisChange.clear) {
          previous = (await _service.load()).contains(kind);
        }
        rethrow;
      }
      saved = true;
    }

    try {
      switch (kind) {
        case LibraryAnalysisFeature.exact:
          _exact.setPaused(true);
          await _exact.analysis.stop();
          await _exact.analysis.whenStopped;
          await save();
        case LibraryAnalysisFeature.similar:
          _similar.setAutomatic(false);
          await _similar.analysis.stop();
          await _similar.analysis.whenStopped;
          await save();
        case LibraryAnalysisFeature.smart:
        case LibraryAnalysisFeature.search:
          await _lifecycle.changeConfiguration(save);
      }
    } finally {
      final active = saved ? enabled : previous;
      if (active) {
        _enabled.add(kind);
      } else {
        _enabled.remove(kind);
      }
      if (kind == LibraryAnalysisFeature.exact) {
        _exact.setPaused(!active);
        if (active) _exact.requestNow();
      } else if (kind == LibraryAnalysisFeature.similar) {
        _similar.setAutomatic(active);
      }
      if (saved && !_closed) {
        event = (feature: kind, change: change, sequence: ++_sequence);
        notifyListeners();
      }
    }
  });

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    installation.removeListener(_modelChanged);
    await _tail;
    for (final tool in _tools.values) {
      tool.dispose();
    }
    dispose();
  }
}
