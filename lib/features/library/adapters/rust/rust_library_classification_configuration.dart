import "../../../../src/rust/api/classification_settings.dart" as native;
import "../../../../src/rust/domain/classification_acceleration.dart"
    as acceleration;
import "../../../../src/rust/domain/classification/work.dart" as work;
import "../../../../src/rust/domain/classification_configuration.dart"
    as contract;
import "../../application/ports/library_classification_configuration.dart";
import "../../domain/library_classification_configuration.dart";
import "library_classification_failure.dart";
import "rust_library_album.dart";

class RustLibraryClassificationConfiguration
    implements LibraryClassificationConfigurationService {
  const RustLibraryClassificationConfiguration();

  @override
  Future<LibraryClassificationAcceleration> loadAcceleration() =>
      invokeClassificationBridge(() async {
        final settings = await native.loadClassificationAcceleration();
        return LibraryClassificationAcceleration(
          gpuEnabled: settings.gpuEnabled,
          preferredGpuId: settings.preferredGpuId,
          availableGpus: List.unmodifiable(
            settings.availableGpus.map((gpu) => (id: gpu.id, name: gpu.name)),
          ),
          deviceName: _deviceName(settings.status),
        );
      });

  @override
  Future<String?> currentDeviceName() => invokeClassificationBridge(
    () async => _deviceName(await native.currentClassificationDevice()),
  );

  static String? _deviceName(acceleration.ClassificationDeviceStatus? status) =>
      switch (status?.device) {
        acceleration.ClassificationComputeDevice_Gpu(:final name) => name,
        acceleration.ClassificationComputeDevice_Cpu() => "CPU",
        null => null,
      };

  @override
  Future<void> saveAcceleration({
    required bool gpuEnabled,
    String? preferredGpuId,
  }) => invokeClassificationBridge(
    () => native.saveClassificationAcceleration(
      gpuEnabled: gpuEnabled,
      preferredGpuId: preferredGpuId,
    ),
  );

  @override
  Future<LibraryClassificationSettings> load() => invokeClassificationBridge(
    () async => classificationSettingsFromRust(
      await native.loadClassificationSettings(),
    ),
  );

  @override
  Future<LibraryClassificationSettings> loadNavigation() =>
      invokeClassificationBridge(
        () async => classificationSettingsFromRust(
          await native.loadClassificationNavigation(),
        ),
      );

  @override
  Future<List<LibraryClassificationCategory>> initialCategories() =>
      invokeClassificationBridge(
        () async => List.unmodifiable(
          (await native.initialClassificationCategories()).map(
            classificationInputFromRust,
          ),
        ),
      );

  @override
  Future<LibraryClassificationSettings> save({
    required String operationId,
    required LibraryClassificationSettings observed,
    required List<LibraryClassificationCategory> categories,
    required LibraryClassificationConfigurationAction action,
  }) => invokeClassificationBridge(
    () async => classificationSettingsFromRust(
      await native.saveClassificationSettings(
        operationId: operationId,
        expectedCatalogRevision: observed.revision,
        expectedDispatchRevision: observed.dispatchRevision,
        categories: categories
            .map(
              (category) => contract.ClassificationCategoryInput(
                id: category.id,
                label: category.label,
                descriptions: category.descriptions,
                icon: category.icon == null
                    ? null
                    : nativeAlbumIcon(category.icon!),
              ),
            )
            .toList(growable: false),
        action: switch (action) {
          LibraryClassificationConfigurationAction.save =>
            contract.ClassificationConfigurationAction.save,
          LibraryClassificationConfigurationAction.enable =>
            contract.ClassificationConfigurationAction.enable,
        },
      ),
    ),
  );

  @override
  Future<LibraryClassificationSettings> changeControl({
    required BigInt expectedRevision,
    required LibraryClassificationControl action,
  }) => invokeClassificationBridge(
    () async => classificationSettingsFromRust(
      await native.changeClassificationControl(
        expectedRevision: expectedRevision,
        action: switch (action) {
          LibraryClassificationControl.pause =>
            contract.ClassificationControlAction.pause,
          LibraryClassificationControl.resume =>
            contract.ClassificationControlAction.continue_,
          LibraryClassificationControl.disable =>
            contract.ClassificationControlAction.disable,
          LibraryClassificationControl.stop =>
            contract.ClassificationControlAction.stop,
        },
      ),
    ),
  );
}

LibraryClassificationCategory classificationInputFromRust(
  contract.ClassificationCategoryInput category,
) => LibraryClassificationCategory(
  id: category.id,
  label: category.label,
  descriptions: List.unmodifiable(category.descriptions),
  icon: category.icon == null ? null : libraryAlbumIconFromRust(category.icon!),
);

LibraryClassificationSettings classificationSettingsFromRust(
  contract.ClassificationSettings settings,
) => LibraryClassificationSettings(
  revision: settings.revision,
  dispatchRevision: settings.dispatchRevision,
  mode: switch (settings.mode) {
    work.ClassificationDispatchMode.disabled =>
      LibraryClassificationMode.disabled,
    work.ClassificationDispatchMode.automatic =>
      LibraryClassificationMode.automatic,
    work.ClassificationDispatchMode.paused => LibraryClassificationMode.paused,
    work.ClassificationDispatchMode.stopped =>
      LibraryClassificationMode.stopped,
  },
  categories: List.unmodifiable(
    settings.categories.map(
      (category) => LibraryClassificationCategory(
        id: category.id,
        label: category.label,
        descriptions: List.unmodifiable(category.descriptions),
        defaultLabel: category.defaultLabel,
        icon: category.icon == null
            ? null
            : libraryAlbumIconFromRust(category.icon!),
      ),
    ),
  ),
  runId: settings.runId,
  installationSelected: settings.installationSelected,
);
