import "../domain/library_models.dart";
import "../domain/library_query_snapshot.dart";
import "../domain/library_state.dart";
import "../domain/library_time_snapshot.dart";
import "library_page_operation.dart";
import "library_retained_catalog_window.dart";
import "library_time_snapshot_reader.dart";
import "library_viewport_reads.dart";

/// Publishes each result and its retained page boundaries in the same turn.
class LibraryViewportStore {
  LibraryViewportStore(this._read, this._write, this._hostDisposed);

  final LibraryState Function() _read;
  final void Function(LibraryState) _write;
  final bool Function() _hostDisposed;
  final reads = LibraryViewportReads();
  final _window = LibraryRetainedCatalogWindow();
  int _generation = 0;
  int _pageDemand = 0;
  bool _disposed = false;

  LibraryState get state => _read();
  bool get disposed => _disposed || _hostDisposed();
  int get generation => _generation;
  int get pageDemand => _pageDemand;
  bool accepts(int generation) => !disposed && generation == _generation;

  int replaceWindow() {
    reads.retire();
    return ++_generation;
  }

  // A completed page or its failure must also defeat an earlier passive read.
  void requestPage() => _pageDemand++;

  void dispose() {
    _disposed = true;
    reads.retire();
  }

  void emit(LibraryState value) {
    if (!disposed) _write(value);
  }

  void seed(LibraryState state) {
    _window.reset(
      assets: state.assets,
      startItemOffset: state.windowStartItemOffset,
      previousCursor: state.previousCursor,
      nextCursor: state.nextCursor,
    );
  }

  void reset(LibraryState value) {
    if (disposed) return;
    seed(value);
    emit(value);
  }

  void publishSnapshot(
    LibraryGalleryQuery query,
    LibraryQuerySnapshot result, {
    LibraryQueryActivity? activity,
  }) {
    final previous = state;
    final removal = previous.taskKind == LibraryTaskKind.remove;
    final snapshot = result.snapshot;
    reset(
      LibraryState.fromSnapshot(snapshot, query: query).copyWith(
        windowStartItemOffset:
            snapshot.queryAnchorResolution?.windowStartItemOffset ?? 0,
        queryActivity: activity ?? previous.queryActivity,
        taskKind: removal ? LibraryTaskKind.remove : null,
        status: removal ? previous.status : null,
        errorMessage: removal ? previous.errorMessage : null,
        removingRootId: previous.removingRootId,
        removingRootDisplayPath: previous.removingRootDisplayPath,
        isRemovalCommitted: previous.isRemovalCommitted,
        completedRemovalRootId: previous.completedRemovalRootId,
        rootRemovalCompletionSequence: previous.rootRemovalCompletionSequence,
        timeline: result.timeline,
        layoutManifest: result.layoutManifest,
        organizationSummary: result.organizationSummary,
      ),
    );
  }

  void publishTime(LibraryTimeSnapshot result) =>
      reset(publishLibraryTimeSnapshot(state, result));

  bool append(LibrarySnapshot snapshot, LibraryPageDirection direction) {
    final current = state;
    final window = _window.merge(
      snapshot,
      current: current,
      direction: direction,
    );
    emit(
      current.copyWith(
        roots: snapshot.roots,
        assets: window.assets,
        catalogPath: snapshot.catalogPath,
        catalogRevision: snapshot.revision,
        queryId: snapshot.queryId,
        windowStartItemOffset: window.startItemOffset,
        previousCursor: window.previousCursor,
        nextCursor: window.nextCursor,
        isLoadingPage: false,
        isLoadingPreviousPage: false,
      ),
    );
    return direction == LibraryPageDirection.previous
        ? snapshot.assets.isNotEmpty
        : window.addedItemCount > 0;
  }
}
