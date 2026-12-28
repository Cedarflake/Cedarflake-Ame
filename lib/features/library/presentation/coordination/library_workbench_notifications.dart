import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_notification_actions.dart";
import "../../application/library_controller.dart";
import "../../application/library_organization_actions.dart";
import "../../application/library_source_availability.dart";
import "../../application/library_workbench_controller.dart";
import "../../application/ports/library_catalog.dart";
import "../../application/ports/library_synchronization.dart";
import "../../domain/library_models.dart";
import "../../domain/library_synchronization_models.dart";
import "../library_conflict_notifications.dart";
import "../library_model_installation_notifications.dart";
import "../library_search_notifications.dart";
import "../library_synchronization_notifications.dart";
import "library_browse_workspaces.dart";
import "library_search.dart";
import "library_synchronization_refresh.dart";

/// Consumes source status for the lifetime of the workbench. Only the folder
/// sidebar needs each status snapshot. Catalog changes use the refresh owner.
class LibraryWorkbenchNotifications {
  LibraryWorkbenchNotifications({
    required this.notifications,
    required LibraryController controller,
    required LibrarySynchronization synchronization,
  }) : _controller = controller {
    searchNotifications = LibrarySearchNotifications(notifications);
    conflicts = LibraryConflictNotifications(notifications);
    _synchronizationNotifications = LibrarySynchronizationNotifications(
      notifications: notifications,
      readRoots: () => controller.libraryState.roots,
    );
    refresh = LibrarySynchronizationRefresh(
      readState: () => controller.libraryState,
      refresh: (revision) =>
          controller.refreshFromSynchronization(catalogRevision: revision),
      onFailureChanged: _synchronizationNotifications.setRefreshFailure,
    );
    _sources = ValueNotifier(
      LibrarySourceObservation(
        synchronization.current,
        controller.libraryState,
      ),
    );
    _subscription = synchronization.watch().listen(_accept);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) {
        _synchronizationNotifications.accept(_sources.value.snapshot);
      }
    });
    refresh.queueRevision(_sources.value.snapshot.catalogRevision);
  }

  final LibraryController _controller;
  final AmeNotificationController notifications;
  late final LibrarySearchNotifications searchNotifications;
  late final LibraryConflictNotifications conflicts;
  late final LibrarySynchronizationNotifications _synchronizationNotifications;
  late final LibrarySynchronizationRefresh refresh;
  late final ValueNotifier<LibrarySourceObservation> _sources;
  late final StreamSubscription<LibrarySynchronizationSnapshot> _subscription;
  bool _disposed = false;

  ValueListenable<LibrarySourceObservation> get sources => _sources;

  void _accept(LibrarySynchronizationSnapshot snapshot) {
    if (_disposed) return;
    _synchronizationNotifications.accept(snapshot);
    _sources.value = LibrarySourceObservation(
      snapshot,
      _controller.libraryState,
    );
    refresh.queueRevision(snapshot.catalogRevision);
  }

  void handle(
    BuildContext context,
    WidgetRef ref,
    AmeNotificationEntry notification, {
    required LibrarySearch search,
    required LibraryBrowseWorkspaces workspaces,
    required Future<void> Function(LibraryRoot) updateRoots,
  }) {
    if (_disposed) return;
    if (handleApplicationNotificationAction(context, ref, notification)) return;
    if (notification.actionId == LibrarySearchNotifications.retryAction) {
      unawaited(searchNotifications.retry(notification, search));
      return;
    }
    if (handleLibraryModelInstallationNotification(
      context,
      ref,
      notification,
    )) {
      return;
    }
    if (conflicts.admit(notification)) {
      unawaited(_showOrganizationConflicts(workspaces));
      return;
    }
    if (ref
        .read(libraryOrganizationActionsProvider.notifier)
        .handleNotification(notification)) {
      return;
    }
    switch (_synchronizationNotifications.admitAction(notification)) {
      case LibrarySynchronizationRefreshRetry():
        refresh.retry();
      case LibrarySynchronizationRootUpdate(:final root):
        unawaited(updateRoots(root));
      case null:
        break;
    }
  }

  Future<void> _showOrganizationConflicts(
    LibraryBrowseWorkspaces workspaces,
  ) async {
    await workspaces.select(LibraryWorkspace.review);
    if (_disposed ||
        workspaces.selected != LibraryWorkspace.review ||
        !workspaces.review.isActive) {
      return;
    }
    await workspaces.review.showConflicts();
  }

  void success(AmeMessage message) {
    if (_disposed) return;
    notifications.publish(
      AmeNotificationDraft(
        title: message,
        message: const AmeRawMessage(""),
        severity: AmeNotificationSeverity.success,
      ),
    );
  }

  void failure(AmeMessage title, Object error) {
    if (_disposed) return;
    notifications.publish(
      AmeNotificationDraft(
        title: title,
        message: switch (error) {
          LibraryCatalogFailure(code: "viewer_query_snapshot_stale") =>
            AmeLabel.organizationLibraryUpdating,
          LibraryCatalogFailure(code: "viewer_page_load_failed") =>
            AmeLabel.organizationViewChanged,
          _ => AmeLabel.operationFailedDetails,
        },
        severity: AmeNotificationSeverity.error,
        technicalCode: error.toString(),
        isPersistent: true,
      ),
    );
  }

  void dispose() {
    _disposed = true;
    refresh.dispose();
    unawaited(_subscription.cancel());
    _sources.dispose();
  }
}
