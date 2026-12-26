import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../features/library/application/library_album_pages.dart";
import "../../features/library/application/library_analysis_settings.dart";
import "analysis_feature_tools.dart";
import "../../features/library/application/library_people.dart";
import "../../features/library/application/library_photo_index_controller.dart";
import "../../features/library/application/library_places.dart";
import "../../features/diagnostics/presentation/widgets/diagnostic_feedback.dart";
import "../../features/library/presentation/library_workbench_destinations.dart";
import "../../features/library/presentation/widgets/library_album_picker.dart";
import "../../features/library/presentation/coordination/library_photo_download.dart";
import "../../features/settings/presentation/default_album_picker.dart";
import "../../features/settings/presentation/pages/ame_settings_page.dart";
import "../../features/settings/presentation/widgets/organization_record_feedback.dart";
import "../../features/settings/presentation/widgets/analysis_settings_tool.dart";
import "../presentation/ame_localizations.dart";
import "../presentation/ports/ame_system_accent.dart";
import "../window/windows_system_accent.dart";

Override systemAccentBinding() =>
    ameSystemAccentProvider.overrideWithValue(const WindowsSystemAccent());

List<Override> workbenchPresentationBindings() => [
  systemAccentBinding(),
  librarySettingsDestinationProvider.overrideWithValue(
    (context, {required hasLibraryRoots, required libraryRootIds}) =>
        AmeSettingsPage(
          hasLibraryRoots: hasLibraryRoots,
          libraryRootIds: libraryRootIds,
          analysisTools: _analysisTools(context),
        ),
  ),
  libraryRecordFeedbackProvider.overrideWithValue(
    (context, ref) =>
        buildDiagnosticFeedback(context, ref) ??
        buildOrganizationRecordFeedback(context, ref),
  ),
  defaultAlbumPickerProvider.overrideWithValue(_pickDefaultAlbum),
];

List<AnalysisSettingsTool> _analysisTools(BuildContext context) {
  final strings = context.l10n;
  final container = ProviderScope.containerOf(context, listen: false);
  return [
    if (container.read(libraryAnalysisSettingsProvider) case final settings?)
      ...analysisFeatureTools(context, settings),
    if (container.read(libraryTextIndexProvider) case final text?)
      AnalysisSettingsTool(
        id: "photo-text",
        icon: Symbols.text_snippet_rounded,
        title: strings.photoTextTitle,
        help: strings.photoTextSettingsHelp,
        confirm: strings.photoTextRemoval,
        impact: strings.photoTextRemovalBody,
        clear: strings.photoTextClear,
        control: text,
        requestModel: (context, retry) =>
            requestPhotoIndex(context, text, retry: retry),
        isDownloading: () => text.downloading,
      ),
    if (container.read(libraryPeopleProvider)?.index case final people?)
      AnalysisSettingsTool(
        id: "people",
        icon: Symbols.people_rounded,
        title: strings.peopleTitle,
        help: strings.peopleSettings,
        confirm: strings.peopleConfirm,
        impact: strings.peopleClearBody,
        clear: strings.peopleClear,
        control: people,
        requestModel: (context, retry) =>
            requestPhotoIndex(context, people, retry: retry),
        isDownloading: () => people.downloading,
      ),
    if (container.read(libraryPlacesProvider)?.index case final places?)
      AnalysisSettingsTool(
        id: "places",
        icon: Symbols.map_rounded,
        title: strings.placeTitle,
        help: strings.placeSettings,
        confirm: strings.placeConfirm,
        impact: strings.placeClearBody,
        clear: strings.placeClear,
        control: places,
      ),
    if (container.read(libraryQualityIndexProvider) case final quality?)
      AnalysisSettingsTool(
        id: "quality",
        icon: Symbols.center_focus_strong_rounded,
        title: strings.qualityTitle,
        help: strings.qualitySettings,
        confirm: strings.qualityRemoval,
        impact: strings.qualityRemovalBody,
        clear: strings.qualityErase,
        control: quality,
      ),
  ];
}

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
  ameSystemAccentProvider,
  librarySettingsDestinationProvider,
  libraryRecordFeedbackProvider,
  defaultAlbumPickerProvider,
];
