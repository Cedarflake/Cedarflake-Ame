import "library_organization.dart";

enum LibraryClassificationMode { disabled, automatic, paused, stopped }

enum LibraryClassificationConfigurationAction { save, enable }

enum LibraryClassificationControl { pause, resume, disable, stop }

class LibraryClassificationAcceleration {
  const LibraryClassificationAcceleration({
    required this.gpuEnabled,
    this.deviceName,
  });
  final bool gpuEnabled;
  final String? deviceName;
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
