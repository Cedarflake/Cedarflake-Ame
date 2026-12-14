import "library_organization.dart";

enum LibraryClassificationMode { disabled, automatic, paused, stopped }

enum LibraryClassificationConfigurationAction { save, enable }

enum LibraryClassificationControl { pause, resume, disable, stop }

typedef LibraryClassificationGpu = ({String id, String name});

class LibraryClassificationAcceleration {
  const LibraryClassificationAcceleration({
    required this.gpuEnabled,
    this.preferredGpuId,
    this.availableGpus = const [],
    this.deviceName,
  }) : assert(gpuEnabled || preferredGpuId == null);
  final bool gpuEnabled;
  final String? preferredGpuId;
  final List<LibraryClassificationGpu> availableGpus;
  final String? deviceName;

  bool get preferredGpuUnavailable =>
      preferredGpuId != null &&
      !availableGpus.any((gpu) => gpu.id == preferredGpuId);

  bool get canSwitchFromGpu {
    if (!gpuEnabled) return false;
    if (deviceName != null) return deviceName != "CPU";
    return availableGpus.isNotEmpty && !preferredGpuUnavailable;
  }
}

class LibraryClassificationCategory {
  const LibraryClassificationCategory({
    required this.id,
    required this.label,
    required this.descriptions,
    this.defaultLabel,
    this.icon,
  });
  final String id;
  final String label;
  final List<String> descriptions;
  final String? defaultLabel;
  final LibraryAlbumIcon? icon;
}

class LibraryClassificationSettings {
  const LibraryClassificationSettings({
    required this.revision,
    required this.dispatchRevision,
    required this.mode,
    required this.categories,
    required this.runId,
    required this.installationSelected,
  });
  final BigInt revision;
  final BigInt dispatchRevision;
  final LibraryClassificationMode mode;
  final List<LibraryClassificationCategory> categories;
  final String? runId;
  final bool installationSelected;

  List<LibraryClassificationCategory> get visibleCategories => categories
      .where((category) => category.id != "other")
      .toList(growable: false);
}
