import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "ports/storage_directory_picker.dart";
import "ports/storage_settings_gateway.dart";
import "storage_settings_controller.dart";

final storageSettingsControllerProvider =
    Provider.autoDispose<StorageSettingsController>((ref) {
      final controller = StorageSettingsController(
        ref.watch(storageSettingsGatewayProvider),
      );
      ref.onDispose(controller.dispose);
      unawaited(controller.load());
      return controller;
    });

final storageSettingsGatewayProvider = Provider<StorageSettingsGateway>((ref) {
  throw StateError(
    "StorageSettingsGateway must be bound during application startup",
  );
});

final storageDirectoryPickerProvider = Provider<StorageDirectoryPicker>((ref) {
  throw StateError(
    "StorageDirectoryPicker must be bound during application startup",
  );
});
