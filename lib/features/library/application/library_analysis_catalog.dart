import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_models.dart";
import "../domain/library_state.dart";
import "../domain/library_synchronization_models.dart";
import "library_browse_admission.dart";
import "library_controller.dart";
import "library_synchronization.dart";
import "library_update_controller.dart";

typedef LibraryAnalysisWork = ({BigInt revision, bool isBusy});

typedef LibraryAnalysisInputs = ({
  LibraryAnalysisWork work,
  Map<String, LibraryRootAvailability> roots,
  Map<String, BigInt> availableGenerations,
});

typedef _Published = ({BigInt? revision, List<LibraryRoot> roots, bool isBusy});

_Published _published(LibraryState state) => (
  revision: state.catalogRevision,
  roots: state.roots,
  isBusy: state.isTaskProcessing || state.isCommittedRemovalReloadPending,
);

({BigInt? revision, String query})? analysisRetryTarget(LibraryState state) {
  if (state.isBusy || state.errorMessage != null) return null;
  if (!LibraryBrowseAdmission(state).canRefreshInBackground) return null;
  return (revision: state.catalogRevision, query: state.queryId);
}

final libraryAnalysisCatalogProvider =
    NotifierProvider.autoDispose<LibraryAnalysisCatalog, LibraryAnalysisInputs>(
      LibraryAnalysisCatalog.new,
    );

/// Background jobs follow committed changes independently of when the visible
/// query catches up. Progress counters never become work requests.
class LibraryAnalysisCatalog extends Notifier<LibraryAnalysisInputs> {
  late _Published _library;
  late bool _updating;
  late LibrarySynchronizationSnapshot _synchronization;

  @override
  LibraryAnalysisInputs build() {
    final synchronization = ref.watch(librarySynchronizationProvider);
    _synchronization = synchronization.current;
    _library = _published(ref.read(libraryControllerProvider));
    _updating = ref.read(libraryUpdateControllerProvider).hasActive;
    ref.listen(libraryControllerProvider.select(_published), (_, next) {
      final rootsChanged = _library.roots != next.roots;
      _library = next;
      _update(rootsChanged: rootsChanged);
    });
    ref.listen(
      libraryUpdateControllerProvider.select((updates) => updates.hasActive),
      (_, active) {
        _updating = active;
        _update();
      },
    );
    final subscription = synchronization.watch().listen((snapshot) {
      if (snapshot.catalogRevision < _synchronization.catalogRevision) return;
      final rootsChanged = !_sameSources(_synchronization, snapshot);
      _synchronization = snapshot;
      _update(rootsChanged: rootsChanged);
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return (
      work: _work,
      roots: Map.unmodifiable(_roots),
      availableGenerations: Map.unmodifiable(_availableGenerations),
    );
  }

  LibraryAnalysisWork get _work {
    final published = _library.revision;
    final synchronized = _synchronization.catalogRevision;
    return (
      revision: published == null || published < synchronized
          ? synchronized
          : published,
      isBusy: _library.isBusy || _updating,
    );
  }

  Map<String, LibraryRootAvailability> get _roots => {
    for (final root in _library.roots)
      root.id:
          _synchronization.roots[root.id]?.availability ?? root.availability,
  };

  Map<String, BigInt> get _availableGenerations => {
    for (final root in _synchronization.roots.values)
      if (root.availability == LibraryRootAvailability.available)
        root.rootId: root.rootGeneration,
  };

  void _update({bool rootsChanged = false}) {
    final work = _work;
    final previous = state;
    if (!rootsChanged && previous.work == work) return;
    final roots = rootsChanged ? _roots : previous.roots;
    final available = rootsChanged
        ? _availableGenerations
        : previous.availableGenerations;
    state = (
      work: work,
      roots: mapEquals(previous.roots, roots)
          ? previous.roots
          : Map.unmodifiable(roots),
      availableGenerations: mapEquals(previous.availableGenerations, available)
          ? previous.availableGenerations
          : Map.unmodifiable(available),
    );
  }
}

bool _sameSources(
  LibrarySynchronizationSnapshot previous,
  LibrarySynchronizationSnapshot next,
) {
  if (previous.roots.length != next.roots.length) return false;
  for (final root in next.roots.values) {
    final old = previous.roots[root.rootId];
    if (old == null ||
        old.availability != root.availability ||
        old.rootGeneration != root.rootGeneration) {
      return false;
    }
  }
  return true;
}
