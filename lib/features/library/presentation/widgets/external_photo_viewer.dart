import "dart:async";

import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../settings/application/ame_preferences.dart";
import "../../application/external_viewer.dart";
import "../../application/library_platform_actions.dart";
import "../coordination/library_viewer_path_actions.dart";
import "library_asset_information_sheet.dart";
import "library_image_viewer.dart";
import "library_loading_indicator.dart";
import "library_path_text.dart";
import "library_viewer_controls.dart";
import "library_viewer_frame.dart";
import "library_viewer_notice.dart";

class ExternalPhotoViewer extends ConsumerWidget {
  const ExternalPhotoViewer({required this.viewer, super.key});

  final ExternalViewer viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(amePreferencesControllerProvider);
    final platform = ref.watch(libraryPlatformActionsProvider);
    void back() => Navigator.of(context).pop();
    return Material(
      child: ListenableBuilder(
        listenable: viewer,
        builder: (context, _) {
          final asset = viewer.asset;
          final previous = viewer.hasPrevious ? () => viewer.step(-1) : null;
          final next = viewer.hasNext ? () => viewer.step(1) : null;
          if (asset == null) {
            return LibraryViewerFrame(
              title: Text(
                displayLibraryFileName(viewer.path),
                overflow: TextOverflow.ellipsis,
              ),
              onBack: back,
              builder: (context, fullscreen, toggle, goBack) =>
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.arrowLeft):
                          ?previous,
                      const SingleActivator(LogicalKeyboardKey.arrowRight):
                          ?next,
                    },
                    child: Focus(
                      autofocus: true,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (viewer.failed)
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(context.l10n.originalImageUnavailable),
                                  TextButton(
                                    onPressed: viewer.retry,
                                    child: Text(context.l10n.retry),
                                  ),
                                ],
                              ),
                            )
                          else
                            const LibraryLoadingIndicator(),
                          LibraryViewerNavigationButton.previous(
                            onPressed: previous,
                          ),
                          LibraryViewerNavigationButton.next(onPressed: next),
                        ],
                      ),
                    ),
                  ),
            );
          }
          final paths = LibraryViewerPathActions(
            platform,
            asset,
            () => identical(viewer.asset, asset),
          );
          return LibraryImageViewer(
            asset: asset,
            sourceReadScheduler: viewer.scheduler,
            position: viewer.position,
            totalItems: viewer.count,
            onPrevious: previous,
            onNext: next,
            onBack: back,
            openBehavior: preferences.viewerOpenBehavior,
            wheelBehavior: preferences.viewerWheelBehavior,
            canDelete: false,
            onInformation: () =>
                unawaited(showLibraryAssetInformation(context, asset)),
            onCopyPath: () => unawaited(paths.copy(context)),
            onRevealFile: () => unawaited(paths.reveal(context)),
            operationNotice: viewer.directoryFailed
                ? LibraryViewerNotice(
                    icon: Symbols.info_rounded,
                    message: context.l10n.photoListFailed,
                    actionLabel: context.l10n.retry,
                    onAction: viewer.retryDirectory,
                  )
                : null,
          );
        },
      ),
    );
  }
}
