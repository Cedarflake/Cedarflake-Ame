import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_analysis_settings.dart";
import "../../domain/library_analysis_settings.dart";
import "../../application/library_classification_configuration.dart";
import "../../application/library_model_installation.dart";
import "../../application/library_model_activation.dart";
import "library_model_download.dart";

Future<void> showLibraryModelSetup(
  BuildContext context,
  WidgetRef ref, {
  bool retry = false,
}) async {
  final configuration = ref.read(libraryClassificationConfigurationProvider);
  final installation = ref.read(libraryModelInstallationProvider);
  if (configuration == null || installation == null) return;
  final settings = ref.read(libraryAnalysisSettingsProvider);
  final target = retry ? installation.target : LibraryAnalysisFeature.smart;
  if (settings != null && target != null && settings.needsModel) {
    await showClassificationDownload(
      context,
      installation,
      search: target == LibraryAnalysisFeature.search,
      start: () => settings.download(target),
    );
    return;
  }
  await showClassificationDownload(
    context,
    installation,
    start: () => installation.start(activateLibraryModel(configuration)),
  );
}

Future<void> showClassificationDownload(
  BuildContext context,
  LibraryModelInstallation installation, {
  required Future<void> Function() start,
  bool search = false,
}) async {
  if (!installation.busy && !installation.canStart) return;
  final strings = context.l10n;
  if (installation.busy && installation.target != null) {
    search = installation.target == LibraryAnalysisFeature.search;
  }
  installation.setDialogVisible(true);
  try {
    await showLibraryModelDownload(
      context,
      dialogKey: const Key("classification-model-download"),
      title: search ? strings.downloadSearchModel : strings.downloadSmartModel,
      details: search
          ? strings.searchModelDetail
          : strings.smartModelDownloadDetail,
      source: installation,
      active: installation.busy,
      progress: () => (
        stage: installation.stage,
        received: installation.progress?.completedBytes ?? 0,
        total: installation.progress?.totalBytes ?? 0,
      ),
      start: start,
      cancel: installation.cancel,
    );
  } finally {
    installation.setDialogVisible(false);
  }
}
