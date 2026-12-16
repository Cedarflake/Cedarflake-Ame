import "dart:async";

import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../domain/library_model_installation.dart";

typedef ModelTransfer = ({
  LibraryModelInstallationStage stage,
  int received,
  int total,
});

/// A single modal follows an application-owned download, including re-opening it in progress.
Future<void> showLibraryModelDownload(
  BuildContext context, {
  required String title,
  required String details,
  required Listenable source,
  required ModelTransfer Function() progress,
  required Future<void> Function() start,
  required VoidCallback cancel,
  required bool active,
  String? confirmLabel,
  String? backgroundLabel,
  Key? dialogKey,
}) => showDialog<void>(
  context: context,
  builder: (_) => _ModelDownloadDialog(
    key: dialogKey,
    confirmLabel: confirmLabel,
    backgroundLabel: backgroundLabel,
    title: title,
    details: details,
    source: source,
    progress: progress,
    start: start,
    cancel: cancel,
    active: active,
  ),
);

class _ModelDownloadDialog extends StatefulWidget {
  const _ModelDownloadDialog({
    required this.title,
    required this.confirmLabel,
    required this.backgroundLabel,
    required this.details,
    required this.source,
    required this.progress,
    required this.start,
    required this.cancel,
    required this.active,
    super.key,
  });
  final String title;
  final String? confirmLabel;
  final String? backgroundLabel;
  final String details;
  final Listenable source;
  final ModelTransfer Function() progress;
  final Future<void> Function() start;
  final VoidCallback cancel;
  final bool active;
  @override
  State<_ModelDownloadDialog> createState() => _ModelDownloadDialogState();
}

class _ModelDownloadDialogState extends State<_ModelDownloadDialog> {
  late bool _started = widget.active;
  bool _submitted = false;
  bool _failed = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.source.addListener(_refresh);
    if (_started) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  @override
  void dispose() {
    widget.source.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted || !_started || _closing) return;
    final stage = widget.progress().stage;
    if (stage == LibraryModelInstallationStage.enabled ||
        stage == LibraryModelInstallationStage.cancelled) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context);
        }
      });
    }
    setState(() {});
  }

  Future<void> _start() async {
    if (_submitted || _closing) return;
    setState(() {
      _started = true;
      _submitted = true;
      _failed = false;
    });
    try {
      await widget.start();
    } on Object {
      _failed = true;
    } finally {
      _submitted = false;
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    void close() => Navigator.pop(context);
    final current = widget.progress();
    final failed =
        _started &&
        (_failed || current.stage == LibraryModelInstallationStage.failed);
    final busy = _started && !failed;
    final stopping = current.stage == LibraryModelInstallationStage.stopping;
    final committing = current.stage == LibraryModelInstallationStage.enabling;
    return AmeDialog(
      title: widget.title,
      content: !busy
          ? Text(failed ? strings.modelTransferFailed : widget.details)
          : _ModelProgress(current: current),
      actions: busy
          ? [
              if (!committing)
                TextButton(
                  key: const Key("model-cancel"),
                  onPressed: stopping ? null : widget.cancel,
                  child: Text(strings.cancelModelDownload),
                ),
              FilledButton(
                key: const Key("model-background"),
                onPressed: close,
                child: Text(widget.backgroundLabel ?? strings.modelBackground),
              ),
            ]
          : [
              TextButton(onPressed: close, child: Text(strings.cancel)),
              FilledButton(
                key: const Key("model-confirm"),
                onPressed: () => unawaited(_start()),
                child: Text(
                  failed
                      ? strings.retry
                      : widget.confirmLabel ?? strings.downloadAndEnable,
                ),
              ),
            ],
    );
  }
}

class _ModelProgress extends StatelessWidget {
  const _ModelProgress({required this.current});
  final ModelTransfer current;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final fraction =
        current.total > 0 &&
            current.stage == LibraryModelInstallationStage.downloading
        ? (current.received / current.total).clamp(0.0, 1.0)
        : null;
    final status = fraction != null
        ? strings.modelDownloadProgress(
            (100 * fraction).floor(),
            current.received / 1000000,
            current.total / 1000000,
          )
        : switch (current.stage) {
            LibraryModelInstallationStage.verifying => strings.modelVerifying,
            LibraryModelInstallationStage.stopping => strings.analysisStopping,
            LibraryModelInstallationStage.enabling ||
            LibraryModelInstallationStage.enabled => strings.applyingModel,
            _ => strings.preparingModelDownload,
          };
    return Column(
      key: const Key("model-download-progress"),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmeDownloadProgress(
          value: fraction,
          semanticsLabel: strings.downloadModel,
        ),
        const SizedBox(height: 12),
        Text(status, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
