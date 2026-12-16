import "../../domain/library_analysis_settings.dart";

abstract interface class LibraryAnalysisService {
  Future<Set<LibraryAnalysisFeature>> load();
  Future<LibraryAnalysisInventory> inventory(LibraryAnalysisFeature feature);
  Future<void> change(
    LibraryAnalysisFeature feature,
    LibraryAnalysisChange change,
  );
}
