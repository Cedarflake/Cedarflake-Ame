import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/ports/viewer_text_reader.dart";
import "../../domain/library_model_installation.dart";
import "../coordination/library_photo_text_selection.dart";
import "library_model_download.dart";

Future<void> showViewerTextDownload(
  BuildContext context,
  LibraryPhotoTextSelection text,
  ViewerTextReader? reader,
) async {
  final strings = context.l10n;
  await showLibraryModelDownload(
    context,
    title: strings.downloadTextModel,
    details: strings.photoTextModelNeeded,
    confirmLabel: strings.downloadModel,
    backgroundLabel: strings.hide,
    source: text,
    active: text.installing,
    progress: () {
      final progress = text.transfer;
      final stage = switch (text.notice) {
        _ when !text.active => LibraryModelInstallationStage.cancelled,
        LibraryTextNotice.failed => LibraryModelInstallationStage.failed,
        _ when !text.installing => LibraryModelInstallationStage.enabled,
        _ when progress == null || progress.total == 0 =>
          LibraryModelInstallationStage.preparing,
        _ when progress.received >= progress.total =>
          LibraryModelInstallationStage.verifying,
        _ => LibraryModelInstallationStage.downloading,
      };
      return (
        stage: stage,
        received: progress?.received ?? 0,
        total: progress?.total ?? 0,
      );
    },
    start: () async {
      if (context.mounted &&
          text.active &&
          (text.notice == LibraryTextNotice.download ||
              text.notice == LibraryTextNotice.failed)) {
        await text.enter(reader: reader, install: true);
      }
    },
    cancel: text.leave,
  );
  if (context.mounted &&
      text.active &&
      text.notice == LibraryTextNotice.download &&
      !text.installing) {
    text.leave();
  }
}
