import "package:flutter_riverpod/misc.dart";

import "../../features/library/adapters/rust/rust_library_analysis_service.dart";
import "../../features/library/application/library_analysis_control.dart";
import "../../features/library/application/library_analysis_settings.dart";
import "../../features/library/domain/library_analysis_settings.dart";
import "../../features/library/domain/library_models.dart";
import "../window/ame_analysis_environment.dart";
import "library_classification_bindings.dart";
import "library_duplicate_bindings.dart";
import "library_photo_index_bindings.dart";
import "library_similarity_bindings.dart";

class LibraryAnalysisBindings {
  LibraryAnalysisBindings._(this._enabled);
  static const _service = RustLibraryAnalysisService();
  final Set<LibraryAnalysisFeature> _enabled;
  late final LibraryAnalysisSettings owner;
  late final AmeAnalysisEnvironment environment;

  static Future<LibraryAnalysisBindings> load() async =>
      LibraryAnalysisBindings._(await _service.load());

  LibraryGalleryDuplicateMode initialMode(
    LibraryGalleryDuplicateMode preferred,
  ) => _enabled.contains(LibraryAnalysisFeature.exact)
      ? preferred
      : LibraryGalleryDuplicateMode.all;

  void attach({
    required LibraryExactAnalysisBindings exact,
    required LibrarySimilarAnalysisBindings similar,
    required LibraryClassificationBindings classification,
    required LibraryPhotoIndexBindings indexes,
  }) {
    final workers = <LibraryBackgroundAnalysis>[
      exact.scheduler,
      similar.scheduler,
      classification.lifecycle,
      ...indexes.workers,
    ];
    environment = AmeAnalysisEnvironment(
      onSuspendedChanged: (suspended) {
        for (final worker in workers) {
          worker.setSuspended(suspended);
        }
      },
      onMemoryPressure: () {
        for (final worker in workers) {
          worker.memoryPressure();
        }
      },
      onError: (error, stack) {
        classification.lifecycle.reportEnvironmentError(error, stack);
        similar.scheduler.reportEnvironmentError(error, stack);
      },
    );
    owner = LibraryAnalysisSettings(
      service: _service,
      enabled: _enabled,
      exact: exact.scheduler,
      similar: similar.scheduler,
      lifecycle: classification.lifecycle,
      configuration: classification.configuration,
      installation: classification.modelInstallation,
    );
  }

  List<Override> get overrides => [
    libraryAnalysisSettingsProvider.overrideWithValue(owner),
  ];
  List<ProviderListenable<Object?>> get requirements => [
    libraryAnalysisSettingsProvider,
  ];
}
