import "package:flutter/widgets.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../application/ports/library_platform_actions.dart";
import "../../domain/library_asset.dart";

/// Routes path actions for viewers that show feedback inside their own route.
class LibraryViewerPathActions {
  const LibraryViewerPathActions(this.platform, this.asset, this.isCurrent);

  final LibraryPlatformActions platform;
  final LibraryAsset asset;
  final bool Function() isCurrent;

  Future<void> copy(BuildContext context) => _perform(
    context,
    () => platform.copyText(asset.displayPath),
    (strings) => strings.copyPathFailed,
  );

  Future<void> reveal(BuildContext context) => _perform(
    context,
    () => platform.revealFile(asset.displayPath),
    (strings) => strings.openInExplorerFailed,
  );

  Future<void> _perform(
    BuildContext context,
    Future<void> Function() action,
    String Function(AppLocalizations) failure,
  ) async {
    if (!context.mounted || !isCurrent()) return;
    try {
      await action();
    } on Object {
      if (context.mounted &&
          isCurrent() &&
          ModalRoute.of(context)?.isCurrent != false) {
        showAmeTransientFeedback(
          context,
          message: failure(context.l10n),
          severity: AmeNotificationSeverity.error,
        );
      }
    }
  }
}
