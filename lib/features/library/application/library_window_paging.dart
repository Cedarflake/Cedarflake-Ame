import "../domain/library_models.dart";
import "../domain/library_state.dart";
import "library_browse_admission.dart";
import "library_catalog.dart";
import "library_foreground_reads.dart";
import "library_page_operation.dart";
import "library_viewport_store.dart";
import "ports/library_catalog.dart";

/// Adjacent pages share cursor admission, deduplication and stale-read recovery.
class LibraryWindowPaging {
  LibraryWindowPaging(this._catalog, this._store, this._recover);

  final LibraryCatalog _catalog;
  final LibraryViewportStore _store;
  final Future<bool> Function(int generation) _recover;
  final _pages = LibraryPageOperation();

  LibraryState get _state => _store.state;

  Future<void> loadNextPage() async {
    await _loadPage(LibraryPageDirection.next);
  }

  Future<bool> loadPreviousPage() => _loadPage(LibraryPageDirection.previous);

  Future<bool> _loadPage(LibraryPageDirection direction) {
    if (_store.disposed) return Future.value(false);
    final state = _state;
    final generation = _store.generation;
    final cursor = direction == LibraryPageDirection.next
        ? state.nextCursor
        : state.previousCursor;
    return _pages.run(generation, cursor, () {
      if (cursor == null || !_store.accepts(generation)) {
        return Future.value(false);
      }
      final current = _state;
      final currentCursor = direction == LibraryPageDirection.next
          ? current.nextCursor
          : current.previousCursor;
      if (state.query != current.query ||
          state.queryId != current.queryId ||
          state.catalogRevision != current.catalogRevision ||
          !identical(cursor, currentCursor) ||
          !LibraryBrowseAdmission(current).canReadPage) {
        return Future.value(false);
      }
      return _load(direction, cursor, generation);
    }, direction: direction);
  }

  Future<bool> _load(
    LibraryPageDirection direction,
    LibraryCatalogCursor cursor,
    int generation,
  ) async {
    final next = direction == LibraryPageDirection.next;
    final before = _state;
    _store.requestPage();
    _store.emit(
      next
          ? before.copyWith(isLoadingPage: true, pageErrorMessage: null)
          : before.copyWith(
              isLoadingPreviousPage: true,
              previousPageErrorMessage: null,
            ),
    );
    try {
      final snapshot = await _store.reads.pages.run(
        () => libraryForegroundReads.run(
          () => _catalog.load(
            maxItems: libraryCatalogWindow,
            query: before.query,
            after: next ? cursor : null,
            before: next ? null : cursor,
          ),
        ),
      );
      if (snapshot == null || !_store.accepts(generation)) {
        return false;
      }
      if (snapshot.revision != _state.catalogRevision ||
          snapshot.queryId != _state.queryId) {
        throw const LibraryCatalogFailure(
          code: "catalog_cursor_stale",
          message: "The gallery query changed while loading another window",
        );
      }
      return _store.append(snapshot, direction);
    } on Object catch (error) {
      if (!_store.accepts(generation)) return false;
      if (error is LibraryCatalogFailure &&
          error.code == "catalog_cursor_stale") {
        try {
          await _recover(generation);
          if (_store.accepts(generation) &&
              (next ? _state.isLoadingPage : _state.isLoadingPreviousPage)) {
            _finish(next);
          }
        } on Object catch (failure) {
          if (_store.accepts(generation)) _finish(next, failure);
        }
      } else {
        _finish(next, error);
      }
      return false;
    }
  }

  void _finish(bool next, [Object? error]) {
    _store.emit(
      next
          ? _state.copyWith(
              isLoadingPage: false,
              pageErrorMessage: error?.toString(),
            )
          : _state.copyWith(
              isLoadingPreviousPage: false,
              previousPageErrorMessage: error?.toString(),
            ),
    );
  }
}
