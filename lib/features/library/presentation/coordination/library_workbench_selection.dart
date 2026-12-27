import "package:flutter/widgets.dart";

import "../../domain/library_state.dart";
import "gallery_selection.dart";

int libraryResultCount(LibraryState state) =>
    state.timeline?.totalItems ??
    state.roots.fold<int>(0, (sum, root) => sum + root.assetCount);

typedef LibrarySelectionScope = ({
  String query,
  BigInt revision,
  bool removalCommitted,
  int removalSequence,
});

LibrarySelectionScope librarySelectionScope(LibraryState state) => (
  query: state.queryId.isNotEmpty
      ? state.queryId
      : state.query.hashCode.toString(),
  revision: state.catalogRevision ?? BigInt.zero,
  removalCommitted: state.isRemovalCommitted,
  removalSequence: state.rootRemovalCompletionSequence,
);

/// Owns the selection currently attached to the shared wall. Explicit choices
/// can follow a revision. Selecting all is bound to one exact publication.
class LibraryWorkbenchSelection extends ChangeNotifier {
  LibraryWorkbenchSelection(LibraryState state)
    : _scope = librarySelectionScope(state) {
    _selection = GallerySelection.empty(_queryId);
  }

  final focus = FocusNode(debugLabel: "Gallery shortcuts");
  LibrarySelectionScope _scope;
  late GallerySelection _selection;
  bool _selecting = false;
  bool _disposed = false;

  GallerySelection get current => _selection;
  bool get isSelecting => _selecting;
  String get _queryId => "${_scope.revision}:${_scope.query}";

  void observe(LibrarySelectionScope next) {
    final previous = _scope;
    if (_disposed || next == previous) return;
    _scope = next;
    if (next.removalSequence != previous.removalSequence ||
        (next.removalCommitted && !previous.removalCommitted) ||
        previous.query != next.query) {
      _replace(GallerySelection.empty(_queryId), false);
      return;
    }
    if (next.removalCommitted) return;
    _replace(
      _selection.rebind(_queryId),
      _selecting && !_selection.isAllMatching,
    );
  }

  void restore(GallerySelection saved, {required bool selecting}) {
    if (_disposed) return;
    if (saved.committed) {
      if (_selection.sharesIntentWith(saved)) clear();
      return;
    }
    final selection = saved.queryId == _queryId
        ? saved
        : saved.rebind(_queryId);
    _replace(selection, selecting && !selection.isEmpty);
  }

  void begin() {
    if (_disposed) return;
    // The button disappears when the selection toolbar takes its place.
    focus.requestFocus();
    _replace(_selection, true);
  }

  void toggle(String id, {required int totalItems}) {
    final next = _selection.toggle(id);
    _replace(next, next.selectedCount(totalItems) > 0);
  }

  void selectAll(LibraryState state) {
    if (libraryResultCount(state) == 0 ||
        librarySelectionScope(state) != _scope) {
      return;
    }
    _replace(_selection.selectAll(), true);
  }

  void clear() => _replace(_selection.clear(), false);

  /// A delayed save can finish after the user has made a new selection.
  void committed(GallerySelection submitted, LibrarySelectionScope scope) {
    if (_disposed) return;
    submitted.markCommitted();
    if (_selection.sharesIntentWith(submitted) && _scope.query == scope.query) {
      clear();
    }
  }

  void _replace(GallerySelection selection, bool selecting) {
    if (_disposed) return;
    _selection = selection;
    _selecting = selecting;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    focus.dispose();
    super.dispose();
  }
}
