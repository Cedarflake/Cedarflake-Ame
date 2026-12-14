import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_classification_configuration.dart";
import "library_classification_lifecycle.dart";
import "ports/library_classification_configuration.dart";

final libraryClassificationConfigurationProvider =
    Provider<LibraryClassificationConfiguration?>(
      (ref) => throw StateError(
        "Library classification configuration binding is required",
      ),
    );

// Check the running session without enumerating adapters on each tick.
final libraryClassificationDeviceChangeProvider = StreamProvider.autoDispose
    .family<String?, LibraryClassificationAcceleration>((ref, observed) {
      final controller = ref.watch(libraryClassificationConfigurationProvider);
      if (controller == null) return const Stream.empty();
      return Stream<void>.periodic(const Duration(seconds: 2))
          .asyncMap((_) => controller.currentDeviceName())
          .where((name) => name != observed.deviceName)
          .take(1);
    });

class LibraryClassificationConfiguration {
  LibraryClassificationConfiguration(this._service, this._lifecycle);
  final LibraryClassificationConfigurationService _service;
  final LibraryClassificationLifecycle _lifecycle;

  Future<LibraryClassificationSettings> load() => _service.load();

  Future<LibraryClassificationAcceleration> loadAcceleration() =>
      _service.loadAcceleration();

  Future<String?> currentDeviceName() => _service.currentDeviceName();

  Future<LibraryClassificationAcceleration> changeAcceleration({
    required bool gpuEnabled,
    String? preferredGpuId,
  }) async {
    await _lifecycle.changeConfiguration(
      () => _service.saveAcceleration(
        gpuEnabled: gpuEnabled,
        preferredGpuId: preferredGpuId,
      ),
    );
    return _service.loadAcceleration();
  }

  Future<LibraryClassificationSettings> loadNavigation() =>
      _service.loadNavigation();

  Future<void> enableManagedInstallation({
    required String operationId,
    required LibraryClassificationSettings observed,
    required Future<void> Function() commitInstallation,
  }) async {
    final retainedCategories = observed.categories;
    final categories = retainedCategories.isEmpty
        ? await _service.initialCategories()
        : retainedCategories;
    await _lifecycle.changeConfiguration(() async {
      await commitInstallation();
      await _service.save(
        operationId: operationId,
        observed: observed,
        categories: categories,
        action: LibraryClassificationConfigurationAction.enable,
      );
    });
  }

  Future<LibraryClassificationSettings> enable({
    required String operationId,
    required LibraryClassificationSettings observed,
  }) async {
    final categories = observed.categories.isEmpty
        ? await _service.initialCategories()
        : observed.categories;
    await _lifecycle.changeConfiguration(
      () => _service.save(
        operationId: operationId,
        observed: observed,
        categories: categories,
        action: LibraryClassificationConfigurationAction.enable,
      ),
    );
    return _service.load();
  }

  Future<LibraryClassificationSettings> changeControl({
    required BigInt expectedRevision,
    required LibraryClassificationControl action,
  }) async {
    await _lifecycle.changeConfiguration(
      () => _service.changeControl(
        expectedRevision: expectedRevision,
        action: action,
      ),
    );
    return _service.load();
  }
}
