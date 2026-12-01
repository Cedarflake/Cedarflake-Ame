import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_platform_actions.dart";
import "../../domain/library_models.dart";
import "library_viewer_notice.dart";
import "library_viewer_copy_scope.dart";

class LibraryViewerOpenActions extends ConsumerStatefulWidget {
  const LibraryViewerOpenActions({
    required this.asset,
    required this.builder,
    super.key,
  });

  final LibraryAsset asset;
  final Widget Function(BuildContext, LibraryViewerOpenData) builder;

  static LibraryViewerOpenData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ViewerOpenScope>()?.data;

  @override
  ConsumerState<LibraryViewerOpenActions> createState() =>
      _LibraryViewerOpenActionsState();
}

class _LibraryViewerOpenActionsState
    extends ConsumerState<LibraryViewerOpenActions> {
  bool _opening = false;
  int _generation = 0;
  _OpenTarget? _failure;
  DateTime? _failedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final copy = LibraryViewerCopyScope.maybeOf(context)?.notification;
    if (copy != null &&
        _failedAt != null &&
        !copy.occurredAt.isBefore(_failedAt!)) {
      _failure = null;
      _failedAt = null;
    }
  }

  @override
  void didUpdateWidget(LibraryViewerOpenActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.locationId != widget.asset.locationId ||
        oldWidget.asset.sourcePath != widget.asset.sourcePath) {
      _generation += 1;
      _failure = null;
      _failedAt = null;
    }
  }

  Future<void> _open(_OpenTarget target) async {
    if (_opening) return;
    final generation = _generation;
    final path = widget.asset.sourcePath;
    setState(() {
      _opening = true;
      _failure = null;
      _failedAt = null;
    });
    try {
      final platform = ref.read(libraryPlatformActionsProvider);
      switch (target) {
        case _OpenTarget.defaultApplication:
          await platform.openFileWithDefaultApplication(path);
        case _OpenTarget.applicationPicker:
          await platform.chooseApplicationForFile(path);
      }
    } on Object {
      if (mounted && generation == _generation) {
        setState(() {
          _failure = target;
          _failedAt = DateTime.now();
        });
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _dismissFailure() {
    if (_failure != null) {
      setState(() {
        _failure = null;
        _failedAt = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final data = LibraryViewerOpenData(
      openDefaultApplication: _opening
          ? null
          : () => _open(_OpenTarget.defaultApplication),
      chooseApplication: _opening
          ? null
          : () => _open(_OpenTarget.applicationPicker),
      dismissFailure: _dismissFailure,
      failedAt: _failedAt,
      notice: failure == null
          ? null
          : LibraryViewerNotice(
              icon: Symbols.info_rounded,
              message: context.l10n.openPhotoInApplicationFailed,
              actionLabel: context.l10n.retry,
              actionKey: const Key("viewer-open-application-retry"),
              onAction: () => _open(failure),
            ),
    );
    return _ViewerOpenScope(
      data: data,
      child: Builder(builder: (context) => widget.builder(context, data)),
    );
  }
}

class LibraryViewerOpenData {
  const LibraryViewerOpenData({
    required this.openDefaultApplication,
    required this.chooseApplication,
    required this.dismissFailure,
    required this.failedAt,
    required this.notice,
  });

  final VoidCallback? openDefaultApplication;
  final VoidCallback? chooseApplication;
  final VoidCallback dismissFailure;
  final Widget? notice;
  final DateTime? failedAt;
}

class _ViewerOpenScope extends InheritedWidget {
  const _ViewerOpenScope({required this.data, required super.child});

  final LibraryViewerOpenData data;

  @override
  bool updateShouldNotify(_ViewerOpenScope oldWidget) => data != oldWidget.data;
}

enum _OpenTarget { defaultApplication, applicationPicker }
