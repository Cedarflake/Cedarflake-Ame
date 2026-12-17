import "dart:async";

import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../library/application/library_analysis_control.dart";
import "../../../library/domain/library_photo_index.dart";
import "settings_section.dart";

class AnalysisSettingsTool {
  const AnalysisSettingsTool({
    required this.id,
    required this.icon,
    required this.title,
    required this.help,
    required this.confirm,
    required this.impact,
    required this.clear,
    required this.control,
    this.countLabel,
    this.requestModel,
    this.isDownloading,
  });

  final String id;
  final IconData icon;
  final String title;
  final String help;
  final String confirm;
  final String impact;
  final String clear;
  final String Function(int)? countLabel;
  final LibraryAnalysisControl control;
  final Future<void> Function(BuildContext, bool)? requestModel;
  final bool Function()? isDownloading;

  Future<void> enable(BuildContext context, {bool retry = false}) =>
      requestModel?.call(context, retry) ?? control.enable(retry: retry);
}

class AnalysisSwitchRow extends StatelessWidget {
  const AnalysisSwitchRow({required this.tool, super.key});

  final AnalysisSettingsTool tool;

  @override
  Widget build(BuildContext context) {
    final index = tool.control;
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: index,
      builder: (context, _) {
        final ready =
            index.checked && index.status.stage != LibraryIndexStage.stopping;
        final transfer = tool.isDownloading?.call() ?? false;
        final subtitle = switch (index.status.stage) {
          LibraryIndexStage.downloading => strings.photoTextDownloading(
            _percent(index.status),
          ),
          LibraryIndexStage.stopping => strings.analysisStopping,
          LibraryIndexStage.failed => strings.analysisTaskFailed,
          _ when transfer => strings.viewModelProgress,
          _ => tool.help,
        };
        void change(bool value) => unawaited(
          value || transfer ? tool.enable(context) : index.disable(),
        );
        return MergeSemantics(
          child: SettingsRow(
            key: Key("settings-${tool.id}"),
            icon: tool.icon,
            title: tool.title,
            subtitle: Text(subtitle),
            onTap: ready ? () => change(!index.automatic) : null,
            trailing: Switch(
              key: Key("automatic-${tool.id}"),
              value: index.automatic,
              onChanged: ready ? change : null,
            ),
          ),
        );
      },
    );
  }
}

int _percent(LibraryIndexProgress status) => status.packageSize == 0
    ? 0
    : (status.downloaded * 100 ~/ status.packageSize).clamp(0, 100);

class AnalysisResultRow extends StatefulWidget {
  const AnalysisResultRow({required this.tool, super.key});

  final AnalysisSettingsTool tool;

  @override
  State<AnalysisResultRow> createState() => _AnalysisResultRowState();
}

class _AnalysisResultRowState extends State<AnalysisResultRow> {
  LibraryAnalysisControl get _control => widget.tool.control;
  bool _loading = true;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_inspect());
  }

  @override
  void didUpdateWidget(AnalysisResultRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tool.control, _control)) {
      _loading = true;
      _clearing = false;
      unawaited(_inspect());
    }
  }

  Future<void> _inspect() async {
    final index = _control;
    await index.inspect();
    if (mounted && identical(_control, index)) setState(() => _loading = false);
  }

  Future<void> _clear() async {
    final tool = widget.tool;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AmeDialog(
        title: tool.confirm,
        content: Text(tool.impact),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            key: Key("confirm-erase-${tool.id}"),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tool.clear),
          ),
        ],
      ),
    );
    if (accepted != true ||
        !mounted ||
        !identical(_control, tool.control) ||
        !_control.checked ||
        (tool.isDownloading?.call() ?? false) ||
        _clearing) {
      return;
    }
    setState(() => _clearing = true);
    await tool.control.disable(clear: true);
    if (mounted && identical(_control, tool.control)) {
      setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final tool = widget.tool;
    return ListenableBuilder(
      listenable: _control,
      builder: (context, _) {
        final status = _control.status;
        final stored = status.hasRecords || status.cursor > 0;
        final stopping = status.stage == LibraryIndexStage.stopping;
        final busy = _loading || _clearing || stopping;
        final failed = status.stage == LibraryIndexStage.failed;
        final retry =
            _control.automatic &&
            (failed || status.skipped > 0) &&
            !status.active;
        final label = switch (status.stage) {
          _ when _loading => strings.analysisReading,
          _ when _clearing => strings.analysisClearing,
          LibraryIndexStage.stopping => strings.analysisStopping,
          LibraryIndexStage.downloading => strings.photoTextDownloading(
            _percent(status),
          ),
          LibraryIndexStage.waiting => strings.photoTextWaiting,
          LibraryIndexStage.preparing => strings.analysisPreparing,
          LibraryIndexStage.failed => strings.analysisResultFailed,
          LibraryIndexStage.reading => strings.qualityProgress(
            status.completed,
            status.total,
          ),
          _ when !stored => strings.analysisEmpty,
          _ when status.completed == 0 && status.skipped == 0 =>
            strings.analysisStored,
          _ =>
            tool.countLabel?.call(status.completed) ??
                strings.analysisChecked(status.completed),
        };
        return SettingsRow(
          icon: tool.icon,
          title: tool.title,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              if (!_loading && status.skipped > 0)
                Text(strings.photoTextSkipped(status.skipped)),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!busy && retry)
                TextButton(
                  onPressed: () => tool.enable(context, retry: true),
                  child: Text(strings.retry),
                ),
              if (!busy && failed && !stored && !_control.automatic)
                TextButton(onPressed: _inspect, child: Text(strings.retry)),
              if (stored || _clearing)
                FilledButton.tonal(
                  key: Key("erase-${tool.id}"),
                  onPressed:
                      busy ||
                          !_control.checked ||
                          (tool.isDownloading?.call() ?? false)
                      ? null
                      : _clear,
                  child: Text(strings.analysisClear),
                ),
            ],
          ),
        );
      },
    );
  }
}
