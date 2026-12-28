import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../app/messages/ame_message.dart";
import "../../../app/notifications/ame_notification_controller.dart";
import "../domain/library_models.dart";
import "library_catalog_commit.dart";
import "library_controller.dart";

sealed class LibraryOrganizationChange {
  const LibraryOrganizationChange();
  const factory LibraryOrganizationChange.records() =
      LibraryOrganizationRecordsChanged;
  const factory LibraryOrganizationChange.albumRetired(String albumId) =
      LibraryOrganizationAlbumRetired;
}

final class LibraryOrganizationRecordsChanged
    extends LibraryOrganizationChange {
  const LibraryOrganizationRecordsChanged();
}

final class LibraryOrganizationAlbumRetired extends LibraryOrganizationChange {
  const LibraryOrganizationAlbumRetired(this.albumId);
  final String albumId;
}

abstract interface class LibraryOrganizationProjection {
  Future<bool> retireAlbums(LibraryAlbumRetirement retirement);
  void Function() prepareAdoption(LibraryGalleryQuery query);
}

class LibraryOrganizationProjectionRegistration {
  LibraryOrganizationProjectionRegistration._(this.projection);
  final LibraryOrganizationProjection projection;
}

/// Committed collection retirement precedes reads and survives a failed refresh.
class LibraryOrganizationPublication {
  LibraryOrganizationPublication(this._ref) {
    _ref.onDispose(() {
      _disposed = true;
      _projection = null;
      _retiredAlbums.clear();
    });
  }

  final Ref _ref;
  final Set<String> _retiredAlbums = {};
  LibraryOrganizationProjectionRegistration? _projection;
  Future<void> _publicationTail = Future<void>.value();
  bool _disposed = false;

  LibraryOrganizationProjectionRegistration attach(
    LibraryOrganizationProjection projection,
  ) {
    final registration = LibraryOrganizationProjectionRegistration._(
      projection,
    );
    if (!_disposed) _projection = registration;
    return registration;
  }

  void detach(LibraryOrganizationProjectionRegistration registration) {
    if (identical(_projection, registration)) _projection = null;
  }

  Future<void> refresh([
    LibraryOrganizationChange change =
        const LibraryOrganizationChange.records(),
  ]) async {
    if (_disposed) return;
    if (change case LibraryOrganizationAlbumRetired(:final albumId)) {
      _retiredAlbums.add(albumId);
    }
    final previous = _publicationTail;
    final released = Completer<void>();
    _publicationTail = released.future;
    try {
      await previous;
      if (!_disposed) await _refresh();
    } finally {
      released.complete();
    }
  }

  Future<bool> _publish(LibraryAlbumRetirement retirement) async {
    final controller = _ref.read(libraryControllerProvider.notifier);
    if (retirement.ids.isEmpty) return controller.refreshCurrentQuery();
    final registration = _projection;
    if (registration == null ||
        !await registration.projection.retireAlbums(retirement) ||
        _disposed ||
        !identical(_projection, registration)) {
      return false;
    }
    final current = _ref.read(libraryControllerProvider).query;
    final target = retirement.target(current);
    final adopt = target == current
        ? null
        : registration.projection.prepareAdoption(target);
    final updated = await controller.refreshCurrentQuery(change: retirement);
    if (!updated || _disposed || !identical(_projection, registration)) {
      return false;
    }
    if (adopt != null && _ref.read(libraryControllerProvider).query == target) {
      adopt();
    }
    return true;
  }

  Future<void> _refresh() async {
    final retirement = LibraryAlbumRetirement(_retiredAlbums);
    var refreshed = false;
    try {
      refreshed = await _publish(retirement);
    } on Object {
      refreshed = false;
    }
    if (_disposed) return;
    final notifications = _ref.read(ameNotificationControllerProvider.notifier);
    if (refreshed) {
      _retiredAlbums.removeAll(retirement.ids);
      notifications.resolve("organization-gallery-refresh");
    } else {
      notifications.publish(
        const AmeNotificationDraft(
          title: AmeLabel.changesSaved,
          message: AmeLabel.libraryRefreshPending,
          severity: AmeNotificationSeverity.warning,
          dedupeKey: "organization-gallery-refresh",
          actionId: "organization.refresh",
          actionLabel: AmeLabel.retry,
          isPersistent: true,
        ),
      );
    }
  }
}

final libraryOrganizationPublicationProvider = Provider(
  LibraryOrganizationPublication.new,
);
