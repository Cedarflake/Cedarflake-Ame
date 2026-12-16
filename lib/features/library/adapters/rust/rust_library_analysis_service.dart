import "../../../../src/rust/api/analysis_settings.dart" as native;
import "../../../../src/rust/domain/analysis_settings.dart" as model;
import "../../application/ports/library_analysis_service.dart";
import "../../domain/library_analysis_settings.dart";

class RustLibraryAnalysisService implements LibraryAnalysisService {
  const RustLibraryAnalysisService();

  model.LibraryAnalysis _kind(LibraryAnalysisFeature feature) =>
      switch (feature) {
        LibraryAnalysisFeature.exact => model.LibraryAnalysis.exact,
        LibraryAnalysisFeature.similar => model.LibraryAnalysis.similar,
        LibraryAnalysisFeature.smart => model.LibraryAnalysis.smart,
        LibraryAnalysisFeature.search => model.LibraryAnalysis.search,
      };

  @override
  Future<Set<LibraryAnalysisFeature>> load() async {
    final prefs = await native.analysisPreferences();
    return {
      if (prefs.exact) LibraryAnalysisFeature.exact,
      if (prefs.similar) LibraryAnalysisFeature.similar,
      if (prefs.smart) LibraryAnalysisFeature.smart,
      if (prefs.search) LibraryAnalysisFeature.search,
    };
  }

  @override
  Future<LibraryAnalysisInventory> inventory(
    LibraryAnalysisFeature feature,
  ) async {
    final result = await native.analysisInventory(kind: _kind(feature));
    return (count: result.count.toInt(), hasRecords: result.hasRecords);
  }

  @override
  Future<void> change(
    LibraryAnalysisFeature feature,
    LibraryAnalysisChange change,
  ) => native.changeAnalysis(
    kind: _kind(feature),
    change: switch (change) {
      LibraryAnalysisChange.enable => model.AnalysisChange.enable,
      LibraryAnalysisChange.disable => model.AnalysisChange.disable,
      LibraryAnalysisChange.clear => model.AnalysisChange.clear,
    },
  );
}
