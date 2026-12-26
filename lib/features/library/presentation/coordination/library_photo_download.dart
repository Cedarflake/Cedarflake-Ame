import "dart:async";

import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../domain/library_model_installation.dart";
import "../../domain/library_photo_index.dart";
import "../widgets/library_model_download.dart";

Future<void> requestPhotoIndex(
  BuildContext context,
  LibraryPhotoIndexController index, {
  bool retry = false,
}) {
  final strings = context.l10n;
  final people = index.kind == LibraryPhotoIndex.people;
  return index.requestEnable(
    retry: retry,
    showDownload: () {
      if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      unawaited(
        showLibraryModelDownload(
          context,
          title: people
              ? strings.downloadPeopleModel
              : strings.downloadTextModel,
          details: people
              ? strings.peopleModelDownloadDetail
              : strings.textModelDownloadDetail,
          source: index,
          active: index.downloading,
          progress: () => _progress(index),
          start: () => index.enable(retry: retry, download: true),
          cancel: () => unawaited(index.disable()),
        ),
      );
    },
  );
}

ModelTransfer _progress(LibraryPhotoIndexController index) {
  final status = index.status;
  final stage = switch (status.stage) {
    LibraryIndexStage.downloading => LibraryModelInstallationStage.downloading,
    LibraryIndexStage.stopping => LibraryModelInstallationStage.stopping,
    LibraryIndexStage.failed => LibraryModelInstallationStage.failed,
    LibraryIndexStage.off => LibraryModelInstallationStage.cancelled,
    _ when index.downloading => LibraryModelInstallationStage.preparing,
    _ => LibraryModelInstallationStage.enabled,
  };
  return (stage: stage, received: status.downloaded, total: status.packageSize);
}
