import "dart:async";

import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_message_text.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_choice.dart";
import "../../../storage/application/storage_settings.dart";
import "../../../storage/domain/storage_models.dart";
import "settings_section.dart";
import "data_settings_section.dart";
import "storage_preview_cleanup_confirmation.dart";
import "storage_settings_error.dart";

class StorageSettingsSection extends ConsumerStatefulWidget {
  const StorageSettingsSection({
    required this.hasLibraryRoots,
    this.libraryRootIds = const <String>{},
    this.openResults,
    super.key,
  });

  final bool hasLibraryRoots;
  final VoidCallback? openResults;
  final Set<String> libraryRootIds;

  @override
  ConsumerState<StorageSettingsSection> createState() =>
      _StorageSettingsSectionState();
}

class _StorageSettingsSectionState
    extends ConsumerState<StorageSettingsSection> {
  @override
  void didUpdateWidget(covariant StorageSettingsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.libraryRootIds, widget.libraryRootIds)) {
      unawaited(ref.read(storageSettingsControllerProvider).rootsChanged());
    }
  }

  Future<void> _chooseCatalogDirectory() async {
    final storage = ref.read(storageSettingsControllerProvider);
    final status = storage.status;
    if (status == null || widget.hasLibraryRoots || storage.saving) {
      return;
    }
    final directory = await ref
        .read(storageDirectoryPickerProvider)
        .pick(currentPath: status.configuredCatalogPath);
    if (directory != null && mounted && !widget.hasLibraryRoots) {
      await storage.save(catalogDirectory: directory);
    }
  }

  Future<void> _choosePreviewDirectory() async {
    final storage = ref.read(storageSettingsControllerProvider);
    final status = storage.status;
    if (status == null || storage.saving) {
      return;
    }
    final directory = await ref
        .read(storageDirectoryPickerProvider)
        .pick(currentPath: status.configuredPreviewRoot);
    if (directory != null && mounted) {
      await storage.save(previewDirectory: directory);
    }
  }

  Future<void> _confirmPreviewCleanup([
    RetiredPreviewRootModel? retiredRoot,
  ]) async {
    final storage = ref.read(storageSettingsControllerProvider);
    if (storage.saving || storage.previews.active) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StoragePreviewCleanupConfirmation(
        retiredDirectory: retiredRoot?.previewRoot,
        retiredDisplayPath: retiredRoot?.displayPath,
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    storage.cleanPreviews(retiredRoot);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ref.watch(storageSettingsControllerProvider),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final storage = ref.read(storageSettingsControllerProvider);
    final status = storage.status;
    final reclamation = storage.catalog.state;
    final cleanup = storage.previews;
    final cleanupError = cleanup.alreadyFinished
        ? context.l10n.cleanupAlreadyFinished
        : switch (storage.cleanupError) {
            null => null,
            StorageSettingsFailure(:final message) => message,
            final error => error.toString(),
          };
    if (status == null) {
      return DataSettingsSection(
        openResults: widget.openResults,
        children: [
          if (storage.settingsError == null)
            SettingsRow(
              key: Key("storage-settings-loading"),
              icon: Symbols.storage_rounded,
              title: context.l10n.loadingStorageSettings,
              subtitle: Text(context.l10n.checkingStoragePaths),
              trailing: SizedBox.square(
                dimension: 24,
                child: AmeCircularProgress(strokeWidth: 2),
              ),
            )
          else
            SettingsRow(
              key: const Key("storage-settings-load-error"),
              icon: Symbols.error_rounded,
              title: context.l10n.storageSettingsUnavailable,
              subtitle: StorageSettingsError(error: storage.settingsError!),
              trailing: FilledButton.tonal(
                onPressed: () => unawaited(storage.load()),
                child: Text(context.l10n.retry),
              ),
            ),
        ],
      );
    }

    final catalogReclamation =
        reclamation.reclamation ?? status.catalogReclamation;

    return DataSettingsSection(
      openResults: widget.openResults,
      children: [
        SettingsRow(
          key: const Key("preview-cleanup-setting"),
          icon: Symbols.cleaning_services_rounded,
          title: _cleanupTitle(
            context.l10n,
            cleanup.update,
            isRetiredRoot: cleanup.target?.previewRoot != null,
          ),
          subtitle: _cleanupSubtitle(
            context.l10n,
            cleanup.update,
            targetDisplayPath: cleanup.target?.displayPath,
          ),
          trailing: cleanup.active
              ? FilledButton.tonal(
                  onPressed: cleanup.cancelling ? null : cleanup.cancel,
                  child: Text(
                    cleanup.cancelling
                        ? context.l10n.cancellingSource
                        : context.l10n.cancel,
                  ),
                )
              : FilledButton.tonal(
                  onPressed: storage.saving
                      ? null
                      : () => _confirmPreviewCleanup(),
                  child: Text(context.l10n.cleanUp),
                ),
        ),
        SettingsRow(
          key: const Key("catalog-reclamation-setting"),
          icon: Symbols.database_rounded,
          title: _catalogReclamationTitle(context.l10n, catalogReclamation),
          subtitle: _catalogReclamationSubtitle(
            context.l10n,
            catalogReclamation,
          ),
          trailing: catalogReclamation.isActive
              ? FilledButton.tonal(
                  onPressed: reclamation.isActionPending
                      ? null
                      : storage.catalog.cancel,
                  child: Text(
                    reclamation.isActionPending
                        ? context.l10n.cancellingSource
                        : context.l10n.cancel,
                  ),
                )
              : catalogReclamation.canRetry
              ? FilledButton.tonal(
                  onPressed: reclamation.isActionPending
                      ? null
                      : storage.catalog.start,
                  child: Text(
                    reclamation.isActionPending
                        ? context.l10n.starting
                        : catalogReclamation.phase ==
                              CatalogReclamationPhase.idle
                        ? context.l10n.cleanUp
                        : context.l10n.retry,
                  ),
                )
              : Text(context.l10n.cleanupNotNeeded),
        ),
        if (reclamation.errorMessage != null)
          SettingsRow(
            key: const Key("catalog-reclamation-error"),
            icon: Symbols.error_rounded,
            title: context.l10n.catalogMaintenanceStatusError,
            subtitle: Text(
              reclamation.errorMessage!.resolve(context.l10n),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            trailing: FilledButton.tonal(
              onPressed: storage.catalog.retry,
              child: Text(context.l10n.retry),
            ),
          ),
        if (cleanupError != null)
          SettingsRow(
            key: const Key("preview-cleanup-error"),
            icon: Symbols.error_rounded,
            title: context.l10n.thumbnailCleanupStatusError,
            subtitle: Text(
              cleanupError,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (status.requiresRestart)
          SettingsRow(
            key: Key("storage-settings-restart-notice"),
            icon: Symbols.restart_alt_rounded,
            title: context.l10n.storageRestartRequired,
            subtitle: Text(context.l10n.existingFilesKept),
          ),
        SettingsRow(
          key: const Key("catalog-location-setting"),
          icon: Symbols.storage_rounded,
          title: context.l10n.catalogStorageLocation,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.catalogStorageHelp(
                  status.configuredCatalogDisplayPath,
                ),
              ),
              Text(
                context.l10n.storageUsageWithDetail(
                  _formatBytes(status.catalogUsedBytes),
                  status.catalogReclaimableBytes > BigInt.zero
                      ? context.l10n.storageUsageDetail(
                          _formatBytes(status.catalogLiveBytes),
                          _formatBytes(status.catalogReclaimableBytes),
                        )
                      : "",
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          trailing: widget.hasLibraryRoots
              ? Text(context.l10n.catalogLocationLocked)
              : FilledButton.tonal(
                  onPressed: storage.saving ? null : _chooseCatalogDirectory,
                  child: Text(context.l10n.change),
                ),
        ),
        SettingsRow(
          key: const Key("preview-location-setting"),
          icon: Symbols.photo_library_rounded,
          title: context.l10n.thumbnailLocation,
          subtitle: Text(
            context.l10n.thumbnailStorageHelp(
              status.configuredPreviewDisplayPath,
            ),
          ),
          trailing: FilledButton.tonal(
            onPressed: storage.saving ? null : _choosePreviewDirectory,
            child: Text(context.l10n.change),
          ),
        ),
        for (final retiredRoot in status.retiredPreviewRoots)
          SettingsRow(
            key: ValueKey("retired-preview-root-${retiredRoot.previewRoot}"),
            icon: Symbols.folder_delete_rounded,
            title: context.l10n.retiredThumbnailDirectory,
            subtitle: Text(
              context.l10n.retiredThumbnailsHelp(retiredRoot.displayPath),
            ),
            trailing:
                cleanup.active &&
                    cleanup.target?.previewRoot == retiredRoot.previewRoot
                ? Text(context.l10n.cleaning)
                : FilledButton.tonal(
                    onPressed: storage.saving || cleanup.active
                        ? null
                        : () => _confirmPreviewCleanup(retiredRoot),
                    child: Text(context.l10n.cleanOldFolder),
                  ),
          ),
        SettingsRow(
          key: const Key("preview-budget-setting"),
          icon: Symbols.data_usage_rounded,
          title: context.l10n.thumbnailBudget,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.thumbnailBudgetHelp),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _usageRatio(
                  status.previewUsedBytes,
                  status.previewBudgetBytes,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.storageUsage(
                  _formatBytes(status.previewUsedBytes),
                ),
              ),
            ],
          ),
          trailing: AmeChoice<BigInt>.menu(
            value: status.previewBudgetBytes,
            selectedLabel: _formatBytes(status.previewBudgetBytes),
            enabled: !storage.saving,
            onSelected: (value) {
              if (value != null && value != status.previewBudgetBytes) {
                unawaited(storage.save(previewBudgetBytes: value));
              }
            },
            entries: [
              for (final bytes in _budgetOptions)
                AmeChoiceEntry(value: bytes, label: _formatBytes(bytes)),
            ],
          ),
        ),
        if (storage.settingsError case final error?)
          SettingsRow(
            key: const Key("storage-settings-error"),
            icon: Symbols.error_rounded,
            title: context.l10n.storageSaveFailed,
            subtitle: StorageSettingsError(error: error),
          ),
        if (storage.saving)
          SettingsRow(
            key: Key("storage-settings-saving"),
            icon: Symbols.sync_rounded,
            title: context.l10n.saving,
            subtitle: Text(context.l10n.storageLocationPending),
            trailing: SizedBox.square(
              dimension: 24,
              child: AmeCircularProgress(strokeWidth: 2),
            ),
          ),
      ],
    );
  }
}

String _catalogReclamationTitle(
  AppLocalizations strings,
  CatalogReclamationModel reclamation,
) {
  return switch (reclamation.phase) {
    CatalogReclamationPhase.idle => strings.optimizeCatalog,
    CatalogReclamationPhase.queued => strings.catalogWaiting,
    CatalogReclamationPhase.inspecting => strings.catalogInspecting,
    CatalogReclamationPhase.waitingForIdle => strings.catalogWaitingIdle,
    CatalogReclamationPhase.checkingCapacity => strings.catalogCheckingSpace,
    CatalogReclamationPhase.converting => strings.catalogOptimizing,
    CatalogReclamationPhase.reclaiming => strings.catalogReclaiming,
    CatalogReclamationPhase.completed => strings.catalogOptimized,
    CatalogReclamationPhase.cancelled => strings.catalogOptimizationCancelled,
    CatalogReclamationPhase.failed => strings.catalogOptimizationFailed,
  };
}

Widget _catalogReclamationSubtitle(
  AppLocalizations strings,
  CatalogReclamationModel reclamation,
) {
  final total = reclamation.reclaimedBytes + reclamation.reclaimableBytes;
  final progress =
      reclamation.phase == CatalogReclamationPhase.reclaiming &&
          total > BigInt.zero
      ? (reclamation.reclaimedBytes.toDouble() / total.toDouble())
            .clamp(0, 1)
            .toDouble()
      : null;
  final status = switch (reclamation.phase) {
    CatalogReclamationPhase.idle =>
      reclamation.reclaimableBytes > BigInt.zero
          ? strings.reclaimableSpace(_formatBytes(reclamation.reclaimableBytes))
          : strings.catalogAutoReclaim,
    CatalogReclamationPhase.queued => strings.catalogRemovalApplied,
    CatalogReclamationPhase.inspecting => strings.catalogEstimating,
    CatalogReclamationPhase.waitingForIdle => strings.catalogBusyWait,
    CatalogReclamationPhase.checkingCapacity =>
      strings.catalogCheckingTempSpace,
    CatalogReclamationPhase.converting => strings.catalogConverting(
      _formatBytes(reclamation.reclaimableBytes),
    ),
    CatalogReclamationPhase.reclaiming => strings.catalogReleasedRemaining(
      _formatBytes(reclamation.reclaimedBytes),
      _formatBytes(reclamation.reclaimableBytes),
    ),
    CatalogReclamationPhase.completed => strings.catalogReleased(
      _formatBytes(reclamation.reclaimedBytes),
    ),
    CatalogReclamationPhase.cancelled => strings.catalogStopped,
    CatalogReclamationPhase.failed =>
      reclamation.errorMessage ?? strings.catalogRetryLater,
  };
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(status),
      if (reclamation.phase == CatalogReclamationPhase.failed &&
          reclamation.requiredTemporaryBytes != null &&
          reclamation.availableTemporaryBytes != null) ...[
        const SizedBox(height: 4),
        Text(
          strings.spaceRequired(
            _formatBytes(reclamation.requiredTemporaryBytes!),
            _formatBytes(reclamation.availableTemporaryBytes!),
          ),
        ),
      ],
      const SizedBox(height: 8),
      AmeLinearProgress(active: reclamation.isActive, value: progress),
    ],
  );
}

String _cleanupTitle(
  AppLocalizations strings,
  PreviewCleanupUpdate? update, {
  required bool isRetiredRoot,
}) {
  final subject = isRetiredRoot
      ? strings.retiredThumbnailDirectory
      : strings.thumbnails;
  return switch (update?.phase) {
    PreviewCleanupPhase.started ||
    PreviewCleanupPhase.running => strings.cleaningSubject(subject),
    PreviewCleanupPhase.completed => strings.cleanupSubjectComplete(subject),
    PreviewCleanupPhase.cancelled => strings.cleanupSubjectCancelled(subject),
    PreviewCleanupPhase.failed => strings.cleanupSubjectFailed(subject),
    null => strings.clearThumbnails,
  };
}

Widget _cleanupSubtitle(
  AppLocalizations strings,
  PreviewCleanupUpdate? update, {
  required String? targetDisplayPath,
}) {
  if (update == null) {
    return Text(strings.thumbnailCleanupHelp);
  }
  final progress = update.totalFiles == BigInt.zero
      ? null
      : (update.processedFiles.toDouble() / update.totalFiles.toDouble())
            .clamp(0, 1)
            .toDouble();
  final status = switch (update.phase) {
    PreviewCleanupPhase.started => strings.countingThumbnails,
    PreviewCleanupPhase.running => strings.cleanupFileProgress(
      update.processedFiles.toString(),
      update.totalFiles.toString(),
      _formatBytes(update.removedBytes),
    ),
    PreviewCleanupPhase.completed => strings.cleanupFilesRemoved(
      update.removedFiles.toString(),
      _formatBytes(update.removedBytes),
    ),
    PreviewCleanupPhase.cancelled => strings.cleanupBeforeStop(
      update.removedFiles.toString(),
    ),
    PreviewCleanupPhase.failed =>
      update.errorMessage ?? strings.thumbnailCleanupFailed,
  };
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (targetDisplayPath != null) ...[
        Text(targetDisplayPath),
        const SizedBox(height: 4),
      ],
      Text(status),
      const SizedBox(height: 8),
      AmeLinearProgress(active: update.isActive, value: progress),
      if (update.issueCount > BigInt.zero) ...[
        const SizedBox(height: 6),
        Text(strings.cleanupFailedFiles(update.issueCount.toString())),
      ],
      if (update.issueMessage != null) ...[
        const SizedBox(height: 4),
        Text(update.issueMessage!),
      ],
    ],
  );
}

final _budgetOptions = <BigInt>[
  for (final gibibytes in [1, 2, 4, 8, 16, 32])
    BigInt.from(gibibytes) * BigInt.from(1024 * 1024 * 1024),
];

double _usageRatio(BigInt used, BigInt budget) {
  if (budget <= BigInt.zero) {
    return 0;
  }
  return (used.toDouble() / budget.toDouble()).clamp(0, 1);
}

String _formatBytes(BigInt bytes) {
  const units = ["B", "KB", "MB", "GB", "TB"];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  final digits = value == value.roundToDouble() || value >= 10 || unit == 0
      ? 0
      : 1;
  return "${value.toStringAsFixed(digits)} ${units[unit]}";
}
