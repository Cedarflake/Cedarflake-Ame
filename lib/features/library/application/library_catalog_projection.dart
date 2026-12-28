import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";
import "library_browse_admission.dart";
import "library_catalog_commit.dart";
import "library_query_projection.dart";
import "library_query_refresh.dart";
import "library_query_snapshot_reader.dart";
import "library_result_change.dart";
import "library_viewport_store.dart";
import "ports/library_catalog.dart";

/// Notifications yield to navigation. Committed changes follow the latest
/// query. Cursor repair stays with the read that encountered a stale cursor.
class LibraryCatalogProjection {
  LibraryCatalogProjection(
    this._catalog,
    this._store,
    this._coordinator,
    this._projections,
    this._retireWindow,
  );

  final LibraryCatalog _catalog;
  final LibraryViewportStore _store;
  final LibraryQueryRefreshCoordinator _coordinator;
  final LibraryQueryProjections _projections;
  final void Function() _retireWindow;

  Future<bool> committed({LibraryCatalogCommit? change}) =>
      _coordinator.refreshCommitted(() {
        final generation = _store.generation;
        final intent = _coordinator.captureScope();
        final state = _store.state;
        final preserve = change?.retires(state.query) != true;
        return _projections.publish(
          (anchor) => _read(
            change?.target(state.query) ?? state.query,
            preserve ? anchor : null,
            activity: change?.activityAfter(state.queryActivity),
            ownsRead: () => intent.isCurrent && _store.accepts(generation),
          ),
          preservePosition: preserve,
        );
      });

  Future<bool> recover(int generation, {bool Function()? stillWanted}) {
    final intent = _coordinator.captureScope();
    bool current() =>
        intent.isCurrent &&
        _store.accepts(generation) &&
        (stillWanted?.call() ?? true);
    return _coordinator.recoverCurrent(() {
      if (!current()) {
        return Future.value(LibraryQueryUpdateOutcome.superseded);
      }
      return _projections.publish(
        (anchor) => _read(_store.state.query, anchor, ownsRead: current),
      );
    });
  }

  Future<LibraryQueryUpdateOutcome> follow(
    LibraryResultChange change, {
    bool Function()? stillWanted,
  }) => _coordinator.runPassive(() {
    final intent = _coordinator.captureScope();
    final generation = _store.generation;
    bool wanted() =>
        intent.isCurrent &&
        _store.accepts(generation) &&
        (stillWanted?.call() ?? true);
    if (!wanted()) return Future.value(LibraryQueryUpdateOutcome.superseded);
    if (!LibraryBrowseAdmission(_store.state).canRefreshInBackground) {
      return Future.value(LibraryQueryUpdateOutcome.busy);
    }
    return _projections.publish((anchor) async {
      // The gallery may have waited for a gesture before capturing its anchor.
      if (!wanted()) return LibraryQueryUpdateOutcome.superseded;
      final previous = _store.state;
      if (!LibraryBrowseAdmission(previous).canRefreshInBackground) {
        return LibraryQueryUpdateOutcome.busy;
      }
      final query = change.target(previous.query);
      if (query == null) return LibraryQueryUpdateOutcome.superseded;

      final demand = _store.pageDemand;
      bool ownsRead() =>
          wanted() &&
          demand == _store.pageDemand &&
          !_store.state.isLoadingVisibleRange;
      return _read(query, anchor, ownsRead: ownsRead, change: change);
    });
  });

  Future<LibraryQueryUpdateOutcome> _read(
    LibraryGalleryQuery query,
    LibraryQueryAnchor? anchor, {
    required bool Function() ownsRead,
    LibraryResultChange? change,
    LibraryQueryActivity? activity,
  }) async {
    final reader = LibraryQuerySnapshotReader.refresh(_catalog, _projections);
    bool current() => ownsRead() && reader.canPublishTo(_projections);
    final LibraryQuerySnapshot? result;
    try {
      result = await _store.reads.refreshes.run(
        () => reader.loadCurrent(
          query: query,
          anchor: anchor,
          canPublish: current,
          minimumRevision: change?.requiredRevision(
            _store.state.catalogRevision,
          ),
        ),
      );
    } on Object catch (error) {
      if (change == null) rethrow;
      if (!current()) return LibraryQueryUpdateOutcome.superseded;
      LibraryQuerySnapshotReader.reportFailure(error, wasSuperseded: false);
      // Catalog revisions already have retry feedback. A scoped result retries
      // the requested query, while the existing page remains readable.
      if (query != _store.state.query) {
        _store.emit(
          _store.state.copyWith(
            queryActivity: LibraryQueryFailed(
              requestedQuery: query,
              message: error.toString(),
            ),
          ),
        );
      }
      return LibraryQueryUpdateOutcome.failed;
    }
    if (result == null || !current()) {
      return LibraryQueryUpdateOutcome.superseded;
    }
    // Retire every cursor issued on the previous window, including those
    // requested while this coherent snapshot was being read.
    _store.replaceWindow();
    _retireWindow();
    _store.publishSnapshot(query, result, activity: activity);
    return LibraryQueryUpdateOutcome.applied;
  }
}
