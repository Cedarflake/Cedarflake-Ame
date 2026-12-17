import "package:flutter_riverpod/misc.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../../features/library/application/ports/library_file_template_store.dart";
import "../../features/library/application/ports/library_view_preference_store.dart";
import "../../features/settings/adapters/platform/organization_archive_picker.dart";
import "../../features/settings/adapters/platform/shared_preferences_ame_store.dart";
import "../../features/settings/application/ame_preferences.dart";
import "../../features/settings/application/organization_archive_picker.dart";
import "../../features/settings/application/ports/ame_preference_store.dart";
import "../../features/settings/application/ports/organization_archive_picker.dart";
import "../../features/settings/domain/ame_preferences.dart";
import "../window/ame_window_placement.dart";
import "platform_dialog_language.dart";

class AmePreferenceStores {
  const AmePreferenceStores({
    required this.application,
    required this.library,
    required this.templates,
    required this.window,
  });

  factory AmePreferenceStores.production({
    SharedPreferencesAsync? preferences,
  }) {
    final store = SharedPreferencesAmeStore(preferences: preferences);
    return AmePreferenceStores(
      application: store,
      library: store,
      templates: store,
      window: store,
    );
  }

  final AmePreferenceStore application;
  final LibraryViewPreferenceStore library;
  final LibraryFileTemplateStore templates;
  final AmeWindowPreferenceStore window;
}

List<Override> settingsBindings({
  required AmePreferenceStore preferenceStore,
  required AmePreferences initialPreferences,
  OrganizationArchivePicker? archivePicker,
}) => [
  amePreferenceStoreProvider.overrideWithValue(preferenceStore),
  initialAmePreferencesProvider.overrideWithValue(initialPreferences),
  organizationArchivePickerProvider.overrideWith(
    (ref) =>
        archivePicker ??
        PlatformOrganizationArchivePicker(() {
          final strings = platformDialogLanguage(ref);
          return (
            type: strings.archiveFileType,
            export: strings.exportAction,
            choose: strings.chooseBackup,
          );
        }),
  ),
];

final settingsRequirements = <ProviderListenable<Object?>>[
  amePreferenceStoreProvider,
  organizationArchivePickerProvider,
];
