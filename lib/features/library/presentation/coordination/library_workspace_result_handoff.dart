import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "library_gallery_query_transition.dart";

// Quality owns its progress and retry UI even before a photo query publishes.
bool hasWorkspacePresentation(LibraryWorkspace workspace, LibraryState state) =>
    switch (workspace) {
      LibraryWorkspace.fileHistory || LibraryWorkspace.quality => true,
      LibraryWorkspace.albums
          when state.query.collection is LibraryAllCollection =>
        true,
      _ => workspace.isBrowsing && state.catalogRevision != null,
    };

/// Refreshes within the same album or quality issue keep their current layout.
bool changesWorkspacePage(
  LibraryWorkspace workspace,
  LibraryGalleryQuery previous,
  LibraryGalleryQuery next,
) {
  if (workspace == LibraryWorkspace.quality) {
    return previous.metadataFilter.quality?.issue !=
        next.metadataFilter.quality?.issue;
  }
  if (workspace != LibraryWorkspace.albums) return false;
  return switch ((previous.collection, next.collection)) {
    (LibraryOnThisDayCollection a, LibraryOnThisDayCollection b) =>
      a.year != b.year,
    (LibraryPersonCollection a, LibraryPersonCollection b) =>
      a.personId != b.personId,
    (LibraryPlacesCollection(), LibraryPlacesCollection()) =>
      previous.metadataFilter.place?.area.id !=
          next.metadataFilter.place?.area.id,
    (LibrarySmartAlbumCollection a, LibrarySmartAlbumCollection b) =>
      a.categoryId != b.categoryId,
    _ => previous.collection != next.collection,
  };
}

/// Holds only the latest position publication while its old pixels leave.
class LibraryWorkspaceResultHandoff {
  LibraryWorkspaceResultHandoff({required this.onPublished});

  final void Function(LibraryGalleryQueryPublication) onPublished;
  LibraryGalleryQueryPublication? _pending;
  bool _awaitingExit = false;

  bool get isAwaitingExit => _awaitingExit;

  void begin() => _awaitingExit = true;

  void publish(LibraryGalleryQueryPublication publication) {
    if (_awaitingExit) {
      _pending = publication;
    } else {
      onPublished(publication);
    }
  }

  void release() {
    _awaitingExit = false;
    final pending = _pending;
    _pending = null;
    if (pending != null) onPublished(pending);
  }

  void dispose() {
    _awaitingExit = false;
    _pending = null;
  }
}
