import "library_classification_configuration.dart";
import "library_identifiers.dart";
import "library_model_installation.dart";

EnablePreparedLibraryModel activateLibraryModel(
  LibraryClassificationConfiguration configuration,
) {
  final operationId = newLibraryOperationId();
  return (commit) async {
    final observed = await configuration.load();
    await configuration.enableManagedInstallation(
      operationId: operationId,
      observed: observed,
      commitInstallation: commit,
    );
  };
}
