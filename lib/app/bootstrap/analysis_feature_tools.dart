import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../features/library/application/library_analysis_settings.dart";
import "../../features/library/domain/library_analysis_settings.dart";
import "../../features/library/presentation/coordination/library_model_setup.dart";
import "../../features/settings/presentation/widgets/analysis_settings_tool.dart";
import "../presentation/ame_localizations.dart";

List<AnalysisSettingsTool> analysisFeatureTools(
  BuildContext context,
  LibraryAnalysisSettings settings,
) {
  final strings = context.l10n;
  return [
    for (final kind in LibraryAnalysisFeature.values)
      _tool(kind, strings, settings),
  ];
}

AnalysisSettingsTool _tool(
  LibraryAnalysisFeature kind,
  AppLocalizations strings,
  LibraryAnalysisSettings settings,
) {
  final (icon, title, help, confirm, impact, count) = switch (kind) {
    LibraryAnalysisFeature.exact => (
      Symbols.file_copy_rounded,
      strings.duplicatePhotos,
      strings.automaticExactHelp,
      strings.clearExactConfirm,
      strings.clearExactImpact,
      strings.analysisDuplicateCount,
    ),
    LibraryAnalysisFeature.similar => (
      Symbols.layers_rounded,
      strings.similarPhotos,
      strings.automaticSimilarHelp,
      strings.clearSimilarConfirm,
      strings.clearSimilarImpact,
      strings.analysisSimilarCount,
    ),
    LibraryAnalysisFeature.smart => (
      Symbols.auto_awesome_rounded,
      strings.smartAlbums,
      strings.automaticSmartHelp,
      strings.clearSmartConfirm,
      strings.clearSmartImpact,
      strings.analysisSmartCount,
    ),
    LibraryAnalysisFeature.search => (
      Symbols.image_search_rounded,
      strings.analysisSearchIndex,
      strings.automaticContentHelp,
      strings.clearContentConfirm,
      strings.clearContentImpact,
      strings.analysisContentCount,
    ),
  };
  final control = settings[kind];
  return AnalysisSettingsTool(
    id: kind.name,
    icon: icon,
    title: title,
    help: help,
    confirm: confirm,
    impact: impact,
    clear: strings.analysisClear,
    control: control,
    countLabel: count,
    isDownloading: kind.usesModel
        ? () =>
              settings.installation.busy &&
              (settings.installation.target ?? kind) == kind
        : null,
    requestModel: !kind.usesModel
        ? null
        : (context, retry) async {
            if (settings.installation.busy || settings.needsModel) {
              await showClassificationDownload(
                context,
                settings.installation,
                search: kind == LibraryAnalysisFeature.search,
                start: () => settings.download(kind),
              );
            } else {
              await control.enable(retry: retry);
            }
          },
  );
}
