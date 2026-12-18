import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "library_gallery_query_transition.dart";

typedef LibraryWorkspacePresentation = ({String kind, Object? value});

/// Identifies the visible destination within a browsing workspace.
LibraryWorkspacePresentation? libraryWorkspacePresentation(
  LibraryWorkspace workspace,
  LibraryGalleryQuery query,
) {
  if (workspace == LibraryWorkspace.quality) {
    return (kind: "quality", value: query.metadataFilter.quality?.issue);
  }
  if (workspace != LibraryWorkspace.albums) return null;
  final collection = query.collection;
  return switch (collection) {
    LibraryAllCollection() => (kind: "landing", value: null),
    LibraryOnThisDayCollection(:final year) => (kind: "memory", value: year),
    LibraryPeopleCollection() => (kind: "people", value: null),
    LibraryPersonCollection(:final personId) => (
      kind: "people",
      value: personId,
    ),
    LibraryPlacesCollection() => (
      kind: "places",
      value: query.metadataFilter.place?.area.id,
    ),
    LibrarySmartAlbumCollection(:final categoryId) => (
      kind: "smart-album",
      value: categoryId,
    ),
    _ => (kind: "collection", value: collection),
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
