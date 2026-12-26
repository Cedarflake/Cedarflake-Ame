import "package:flutter_riverpod/misc.dart";

import "../../features/library/adapters/platform/file_selector_directory_picker.dart";
import "../../features/library/adapters/platform/windows_library_platform_actions.dart";
import "../../features/library/adapters/platform/windows_image_clipboard.dart";
import "../../features/library/application/directory_picker.dart";
import "../../features/library/application/library_platform_actions.dart";
import "../../features/library/application/library_image_clipboard.dart";
import "../../features/library/application/library_view_preferences.dart";
import "../../features/library/application/library_file_templates.dart";
import "../../features/library/application/ports/library_file_template_store.dart";
import "../../features/library/application/ports/directory_picker.dart";
import "../../features/library/application/ports/library_platform_actions.dart";
import "../../features/library/application/ports/library_image_clipboard.dart";
import "../../features/library/application/ports/library_view_preference_store.dart";
import "../../features/library/domain/library_view_preferences.dart";
import "platform_dialog_language.dart";

Override libraryPlatformActionsBinding([
  LibraryPlatformActions actions = const WindowsLibraryPlatformActions(),
]) => libraryPlatformActionsProvider.overrideWithValue(actions);

List<Override> libraryPlatformBindings({
  required LibraryViewPreferenceStore preferenceStore,
  required LibraryFileTemplateStore templateStore,
  required LibraryViewPreferences initialPreferences,
  DirectoryPicker? directoryPicker,
  LibraryPlatformActions platformActions =
      const WindowsLibraryPlatformActions(),
  LibraryImageClipboard imageClipboard = const WindowsImageClipboard(),
}) => [
  directoryPickerProvider.overrideWith(
    (ref) =>
        directoryPicker ??
        FileSelectorDirectoryPicker(
          () => platformDialogLanguage(ref).chooseFolder,
        ),
  ),
  libraryPlatformActionsBinding(platformActions),
  libraryImageClipboardProvider.overrideWithValue(imageClipboard),
  libraryViewPreferenceStoreProvider.overrideWithValue(preferenceStore),
  libraryFileTemplateStoreProvider.overrideWithValue(templateStore),
  initialLibraryViewPreferencesProvider.overrideWithValue(initialPreferences),
];

final libraryPlatformRequirements = <ProviderListenable<Object?>>[
  directoryPickerProvider,
  libraryPlatformActionsProvider,
  libraryImageClipboardProvider,
  libraryViewPreferenceStoreProvider,
  libraryFileTemplateStoreProvider,
];
