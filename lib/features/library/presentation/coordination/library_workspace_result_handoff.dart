import "library_gallery_query_transition.dart";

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
