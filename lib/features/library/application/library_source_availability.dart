import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_models.dart";
import "../domain/library_state.dart";
import "../domain/library_synchronization_models.dart";
import "library_controller.dart";
import "library_synchronization.dart";

extension on LibrarySynchronizationSnapshot {
  bool covers(BigInt? revision) =>
      isRunning && (revision == null || catalogRevision >= revision);

  Map<String, LibraryRootSynchronizationStatus> statusesForCatalog(
    BigInt? revision,
  ) => covers(revision) ? roots : const {};
}

/// An unrelated publication can advance the catalog between watcher polls.
/// Carry labels across that gap only for the same folder and published scan.
class LibrarySourceObservation {
  LibrarySourceObservation(this.snapshot, LibraryState catalog)
    : _observed = snapshot.covers(catalog.catalogRevision)
          ? catalog.roots
          : const [];

  final LibrarySynchronizationSnapshot snapshot;
  final List<LibraryRoot> _observed;

  Map<String, LibraryRootSynchronizationStatus> statusesFor(
    LibraryState catalog,
  ) {
    if (snapshot.covers(catalog.catalogRevision)) return snapshot.roots;
    if (_observed.isEmpty) return const {};
    final previous = {for (final root in _observed) root.id: root};
    final retained = <String, LibraryRootSynchronizationStatus>{};
    for (final root in catalog.roots) {
      final old = previous[root.id];
      final status = snapshot.statusFor(root.id);
      if (old != null &&
          status != null &&
          old.path == root.path &&
          old.activeScanId == root.activeScanId &&
          status.availability == root.availability) {
        retained[root.id] = status;
      }
    }
    return retained;
  }
}

// A folder can disappear or return without publishing a new gallery revision.
// Progress alone must not invalidate the gallery or the update selection.
final libraryUpdateConfiguredRootsProvider =
    Provider.autoDispose<List<LibraryRoot>>((ref) {
      final (roots, revision) = ref.watch(
        libraryControllerProvider.select((s) => (s.roots, s.catalogRevision)),
      );
      final synchronization = ref.watch(librarySynchronizationProvider);
      final current = synchronization.current.statusesForCatalog(revision);
      final resolved = List<LibraryRoot>.unmodifiable([
        for (final root in roots)
          root.withAvailability(_availability(root, current[root.id])),
      ]);
      final subscription = synchronization.watch().listen((snapshot) {
        final statuses = snapshot.statusesForCatalog(revision);
        for (var i = 0; i < roots.length; i++) {
          final root = roots[i];
          if (_availability(root, statuses[root.id]) !=
              resolved[i].availability) {
            ref.invalidateSelf();
            return;
          }
        }
      });
      ref.onDispose(() => unawaited(subscription.cancel()));
      return resolved;
    });

LibraryRootAvailability _availability(
  LibraryRoot root,
  LibraryRootSynchronizationStatus? status,
) {
  // First import has no live watcher yet. Keep the catalog's folder probe.
  if (status == null || status.isAwaitingFirstImport) return root.availability;
  return status.availability;
}

final libraryUpdateRetainedRootProvider = Provider<String?>((ref) {
  return ref.watch(
    libraryControllerProvider.select((library) => library.retainedScanRootId),
  );
});

final libraryUpdateSourcesProvider = Provider.autoDispose<LibraryUpdateSources>(
  (ref) {
    final roots = ref.watch(libraryUpdateConfiguredRootsProvider);
    final retained = ref.watch(libraryUpdateRetainedRootProvider);
    return LibraryUpdateSources(roots.where((root) => root.id != retained));
  },
);

/// A confirmed update belongs to the selected path even if its folder ID survives relocation.
class LibraryUpdateSources {
  LibraryUpdateSources(Iterable<LibraryRoot> configured)
    : _byId = Map.unmodifiable({for (final root in configured) root.id: root});

  final Map<String, LibraryRoot> _byId;

  List<LibraryRoot> get roots => _byId.values.toList(growable: false);

  LibraryRoot? available(String id) {
    final root = _byId[id];
    return root?.availability == LibraryRootAvailability.available
        ? root
        : null;
  }

  LibraryRoot? current(LibraryRoot selected) {
    final root = available(selected.id);
    return root?.path == selected.path ? root : null;
  }

  Iterable<String> confirmedIds(Iterable<LibraryRoot> selected) sync* {
    for (final root in selected) {
      if (current(root) != null) yield root.id;
    }
  }
}
