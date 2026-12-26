import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion_theme.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../application/external_viewer.dart";
import "../widgets/external_photo_viewer.dart";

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
          AmeScrollMotionTheme(child: ExternalPhotoViewer(viewer: viewer)),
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
