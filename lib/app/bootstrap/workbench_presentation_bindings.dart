import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../features/library/application/library_album_pages.dart";
import "../../features/library/application/library_people.dart";
import "../../features/library/application/library_photo_index_controller.dart";
import "../../features/library/application/library_places.dart";
import "../../features/diagnostics/presentation/diagnostic_feedback.dart";
import "../../features/library/presentation/library_workbench_destinations.dart";
import "../../features/library/presentation/widgets/library_album_picker.dart";
import "../../features/library/presentation/widgets/library_photo_text_dialog.dart";
import "../../features/library/presentation/widgets/library_people_dialog.dart";
import "../../features/library/presentation/widgets/library_places_dialog.dart";
import "../../features/library/presentation/widgets/library_quality_dialog.dart";
import "../../features/settings/presentation/default_album_picker.dart";
import "../../features/settings/presentation/pages/ame_settings_page.dart";
import "../../features/settings/presentation/widgets/organization_record_feedback.dart";
import "../presentation/ame_localizations.dart";

List<Override> workbenchPresentationBindings() => [
  librarySettingsDestinationProvider.overrideWithValue(
    (context, {required hasLibraryRoots, required libraryRootIds}) =>
        AmeSettingsPage(
          hasLibraryRoots: hasLibraryRoots,
          libraryRootIds: libraryRootIds,
          analysisTools: [
            (
              key: const Key("settings-photo-text"),
              icon: Symbols.text_snippet_rounded,
              title: context.l10n.photoTextTitle,
              subtitle: context.l10n.photoTextSettingsHelp,
              open: (context) => showLibraryPhotoText(context),
            ),
            if (ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(libraryQualityIndexProvider)
                case final quality?)
              (
                key: const Key("settings-quality"),
                icon: Symbols.center_focus_strong_rounded,
                title: context.l10n.qualityTitle,
                subtitle: context.l10n.qualitySettings,
                open: (context) => showLibraryQuality(context, quality),
              ),
            if (ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(libraryPlacesProvider)
                case final places?)
              (
                key: const Key("settings-places"),
                icon: Symbols.map_rounded,
                title: context.l10n.placeTitle,
                subtitle: context.l10n.placeSettings,
                open: (context) => showLibraryPlaces(context, places),
              ),
            if (ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(libraryPeopleProvider)
                case final people?)
              (
                key: const Key("settings-people"),
                icon: Symbols.people_rounded,
                title: context.l10n.peopleTitle,
                subtitle: context.l10n.peopleSettings,
                open: (context) =>
                    showLibraryPeople(context, people, browse: false),
              ),
          ],
        ),
  ),
  libraryRecordFeedbackProvider.overrideWithValue(
    (context, ref) =>
        buildDiagnosticFeedback(context, ref) ??
        buildOrganizationRecordFeedback(context, ref),
  ),
  defaultAlbumPickerProvider.overrideWithValue(_pickDefaultAlbum),
];

Future<DefaultAlbumSelection?> _pickDefaultAlbum(
  BuildContext context,
  String? initialAlbumId,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final current = initialAlbumId == null
      ? null
      : container.read(libraryAlbumProvider(initialAlbumId)).value;
  final result = await showLibraryAlbumPicker(
    context: context,
    actionLabel: context.l10n.choose,
    actionIcon: Symbols.check_rounded,
    clearLabel: context.l10n.notSet,
    clearIcon: Symbols.close_rounded,
    initialAlbum: current,
  );
  return result == null ? null : (albumId: result.album?.id);
}

final workbenchPresentationRequirements = <ProviderListenable<Object?>>[
  librarySettingsDestinationProvider,
  libraryRecordFeedbackProvider,
  defaultAlbumPickerProvider,
];
