import "package:flutter_riverpod/misc.dart";

import "../../features/library/adapters/rust/rust_library_analysis_service.dart";
import "../../features/library/application/library_analysis_settings.dart";
import "../../features/library/domain/library_analysis_settings.dart";
import "../../features/library/domain/library_models.dart";
import "library_classification_bindings.dart";
import "library_duplicate_bindings.dart";
import "library_similarity_bindings.dart";

class LibraryAnalysisBindings {
  LibraryAnalysisBindings._(this._enabled);
  static const _service = RustLibraryAnalysisService();
  final Set<LibraryAnalysisFeature> _enabled;
  late final LibraryAnalysisSettings owner;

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
  }) {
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
