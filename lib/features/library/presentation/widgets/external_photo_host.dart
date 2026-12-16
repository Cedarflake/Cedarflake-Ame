import "dart:async";

import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion_theme.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../../settings/application/ame_preferences.dart";
import "../../application/external_viewer.dart";
import "../../application/library_platform_actions.dart";
import "library_asset_information_sheet.dart";
import "library_image_viewer.dart";
import "library_loading_indicator.dart";
import "library_path_text.dart";
import "library_viewer_controls.dart";
import "library_viewer_frame.dart";
import "library_viewer_notice.dart";

class ExternalPhotoHost extends ConsumerStatefulWidget {
  const ExternalPhotoHost({
    required this.paths,
    required this.child,
    super.key,
  });

  final Stream<String>? paths;
  final Widget child;

  @override
  ConsumerState<ExternalPhotoHost> createState() => _ExternalPhotoHostState();
}

class _ExternalPhotoHostState extends ConsumerState<ExternalPhotoHost> {
  StreamSubscription<String>? _subscription;
  MaterialPageRoute<void>? _route;
  ExternalViewer? _viewer;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(ExternalPhotoHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paths != oldWidget.paths) {
      unawaited(_subscription?.cancel());
      _subscribe();
    }
  }

  void _subscribe() {
    _subscription = widget.paths?.listen(
      _open,
      onError: (Object error) {
        if (!mounted) return;
        showAmeTransientFeedback(
          context,
          message: context.l10n.originalImageUnavailable,
          severity: AmeNotificationSeverity.error,
        );
      },
    );
  }

  void _open(String path) {
    if (!mounted) return;
    final existing = _route;
    if (existing != null && existing.isActive) {
      // A dialog or sheet belongs to the previous file. Retire it before replacing that file.
      if (!existing.isCurrent) {
        existing.navigator?.popUntil((top) => top is! PopupRoute);
      }
      if (existing.isCurrent) {
        _viewer!.open(path);
        return;
      }
    }
    final viewer = ExternalViewer(ref.read(externalPhotosProvider))..open(path);
    final route = MaterialPageRoute<void>(
      builder: (context) =>
          AmeScrollMotionTheme(child: _ExternalPhotoScreen(viewer: viewer)),
    );
    _route = route;
    _viewer = viewer;
    unawaited(Navigator.of(context).push(route));
    unawaited(
      route.completed.whenComplete(() {
        if (identical(route, _route)) {
          _route = null;
          _viewer = null;
        }
        viewer.dispose();
      }),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ExternalPhotoScreen extends ConsumerWidget {
  const _ExternalPhotoScreen({required this.viewer});

  final ExternalViewer viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(amePreferencesControllerProvider);
    final platform = ref.watch(libraryPlatformActionsProvider);
    void back() => Navigator.of(context).pop();
    Future<void> perform(Future<void> Function() action, String failure) async {
      try {
        await action();
      } on Object {
        if (context.mounted) {
          showAmeTransientFeedback(
            context,
            message: failure,
            severity: AmeNotificationSeverity.error,
          );
        }
      }
    }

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
            onCopyPath: () => unawaited(
              perform(
                () => platform.copyText(asset.displayPath),
                context.l10n.copyPathFailed,
              ),
            ),
            onRevealFile: () => unawaited(
              perform(
                () => platform.revealFile(asset.displayPath),
                context.l10n.openInExplorerFailed,
              ),
            ),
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
