import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../library/application/library_classification_configuration.dart";
import "../../../library/domain/library_classification_configuration.dart";
import "settings_section.dart";

typedef _DeviceChoice = ({bool gpuEnabled, String? preferredGpuId});

typedef AnalysisSettingsTool = ({
  Key key,
  IconData icon,
  String title,
  String subtitle,
  void Function(BuildContext) open,
});

class AnalysisSettingsSection extends ConsumerStatefulWidget {
  const AnalysisSettingsSection({this.tools = const [], super.key});
  final List<AnalysisSettingsTool> tools;

  @override
  ConsumerState<AnalysisSettingsSection> createState() =>
      _AnalysisSettingsSectionState();
}

class _AnalysisSettingsSectionState
    extends ConsumerState<AnalysisSettingsSection> {
  static const _failureKey = "settings.analysisDevice";
  LibraryClassificationAcceleration? _settings;
  bool _saving = false;
  bool _loading = false;
  bool _loadFailed = false;
  bool _visible = false;

  bool get _ready => _visible && !_saving && !_loading && !_loadFailed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible =
        TickerMode.valuesOf(context).enabled && Visibility.of(context);
    if (_visible == visible) return;
    _visible = visible;
    if (visible && !_saving) unawaited(_load());
  }

  Future<void> _load() async {
    if (!mounted || _loading) return;
    setState(() => _loading = true);
    try {
      final controller = ref.read(libraryClassificationConfigurationProvider);
      if (controller == null) return;
      final settings = await controller.loadAcceleration();
      if (mounted) {
        setState(() {
          _settings = settings;
          _loadFailed = false;
        });
      }
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(_DeviceChoice choice) async {
    if (!_ready) return;
    final settings = _settings;
    if (settings == null) return;
    final id = choice.preferredGpuId;
    if (id != null && !settings.availableGpus.any((gpu) => gpu.id == id)) {
      return;
    }
    final controller = ref.read(libraryClassificationConfigurationProvider);
    if (controller == null) return;
    setState(() => _saving = true);
    try {
      final saved = await controller.changeAcceleration(
        gpuEnabled: choice.gpuEnabled,
        preferredGpuId: id,
      );
      if (!mounted) return;
      setState(() => _settings = saved);
      ref.read(ameNotificationControllerProvider.notifier).resolve(_failureKey);
    } on Object catch (error) {
      // The preference can be committed even when reopening the worker fails.
      await _load();
      if (!mounted) return;
      ref
          .read(ameNotificationControllerProvider.notifier)
          .publish(
            AmeNotificationDraft(
              title: AmeLabel.analysisDeviceFailed,
              message: AmeLabel.analysisDeviceRetry,
              dedupeKey: _failureKey,
              detail: AmeRawMessage(error.toString()),
              severity: AmeNotificationSeverity.error,
              isPersistent: true,
            ),
          );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    if (_ready && settings != null && settings.canSwitchFromGpu) {
      ref.listen(libraryClassificationDeviceChangeProvider(settings), (
        _,
        change,
      ) {
        if (!_ready || !identical(settings, _settings)) return;
        if (change.hasError) {
          setState(() => _loadFailed = true);
        } else if (change.hasValue) {
          unawaited(_load());
        }
      });
    }
    return SettingsSection(
      title: widget.tools.isEmpty
          ? context.l10n.smartAlbums
          : context.l10n.analysisSettings,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => SettingsRow(
            icon: Symbols.memory_rounded,
            title: context.l10n.analysisDevice,
            subtitle: Text(_description),
            trailing: _deviceMenu(settings, constraints.maxWidth / 2),
          ),
        ),
        for (final tool in widget.tools)
          SettingsRow(
            key: tool.key,
            title: tool.title,
            icon: tool.icon,
            subtitle: Text(tool.subtitle),
            trailing: const Icon(Symbols.chevron_right_rounded),
            onTap: () => tool.open(context),
          ),
      ],
    );
  }

  Widget? _deviceMenu(
    LibraryClassificationAcceleration? settings,
    double maximumWidth,
  ) {
    final strings = context.l10n;
    if (_loadFailed) {
      return FilledButton.tonal(
        onPressed: _loading ? null : _load,
        child: Text(strings.retry),
      );
    }
    if (settings == null) return null;
    final selected = (
      gpuEnabled: settings.gpuEnabled,
      preferredGpuId: settings.preferredGpuId,
    );
    return Semantics(
      label: strings.analysisDevice,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maximumWidth),
        child: AmeChoice<_DeviceChoice>.menu(
          key: const Key("settings-analysis-device"),
          value: selected,
          selectedLabel: strings.analysisGpuUnavailable,
          enabled: !_saving && !_loading,
          entries: [
            AmeChoiceEntry(
              value: (gpuEnabled: true, preferredGpuId: null),
              label: strings.analysisDeviceAutomatic,
            ),
            for (final gpu in settings.availableGpus)
              AmeChoiceEntry(
                value: (gpuEnabled: true, preferredGpuId: gpu.id),
                label: gpu.name,
              ),
            AmeChoiceEntry(
              value: (gpuEnabled: false, preferredGpuId: null),
              label: strings.analysisDeviceCpu,
            ),
          ],
          onSelected: (choice) {
            if (choice != null && choice != selected) unawaited(_save(choice));
          },
        ),
      ),
    );
  }

  String get _description {
    if (_loading) return context.l10n.loadingSettings;
    if (_loadFailed) return context.l10n.settingsReadFailed;
    if (_saving) return context.l10n.switchingAnalysisDevice;
    final settings = _settings;
    if (settings == null) return context.l10n.loadingSettings;
    final deviceName = settings.deviceName;
    if (deviceName != null) return context.l10n.smartAlbumsDevice(deviceName);
    if (!settings.gpuEnabled ||
        settings.preferredGpuUnavailable ||
        settings.availableGpus.isEmpty) {
      return context.l10n.smartAlbumsCpu;
    }
    if (settings.preferredGpuId != null) {
      return context.l10n.smartAlbumsSelectedGpu;
    }
    return context.l10n.smartAlbumsPreferGpu;
  }
}
