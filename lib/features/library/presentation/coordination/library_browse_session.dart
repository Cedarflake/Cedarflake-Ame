import "../../application/library_quality_scope.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_query_activity.dart";
import "gallery_selection.dart";
import "library_organization_mode.dart";

/// Each workspace owns its last successful visit independently of the next
/// attempt. Cancelling or failing a read cannot overwrite the return position.
class LibraryBrowseSession {
  LibraryBrowseSession(this.workspace) : assert(workspace.isBrowsing);

  final LibraryWorkspace workspace;
  LibraryReviewBrowseState? _retained;
  LibraryReviewBrowseState? _opening;
  LibraryQueryFailed? _failure;
  bool Function(LibraryGalleryQuery)? _retiredScope;

  LibraryQueryFailed? get failure => _failure;
  LibraryReviewBrowseState? get opening => _opening;
  LibraryReviewBrowseState? get retained => _retained;

  bool get needsAdmission {
    final opening = _opening;
    return workspace == LibraryWorkspace.review &&
        opening != null &&
        opening.query.newSinceAdmission == null;
  }

  void suspend(
    LibraryReviewBrowseState current, {
    required LibraryWorkspace destination,
  }) {
    final retired = _retiredScope;
    _retiredScope = null;
    if (retired != null && retired(current.query)) {
      _retained = null;
      return;
    }
    if (workspace == LibraryWorkspace.review) {
      // Gallery retains its own return scope, independently of this queue.
      _retained = current;
      return;
    }
    if (workspace == LibraryWorkspace.albums &&
        current.query.collection is LibraryAllCollection) {
      _retained = null;
      return;
    }
    final keepPosition =
        workspace == LibraryWorkspace.quality ||
        destination == LibraryWorkspace.quality;
    _retained = LibraryReviewBrowseState(
      query: current.query,
      selection: current.selection.clear(),
      isSelecting: false,
      position: keepPosition ? current.position : null,
    );
  }

  LibraryReviewBrowseState destination(
    LibraryGalleryQuery gallery,
    LibraryIndexProgress quality,
  ) {
    final opening = _opening;
    if (opening != null) return opening;
    final previous = _retained;
    if (workspace == LibraryWorkspace.quality) {
      final query = LibraryQualityScope.open(
        base: gallery,
        progress: quality,
        previous: previous?.query,
      );
      return LibraryReviewBrowseState(
        query: query,
        selection: GallerySelection.empty(""),
        isSelecting: false,
        position: previous?.query == query ? previous?.position : null,
      );
    }
    if (previous != null) return previous;
    final query = workspace == LibraryWorkspace.review
        ? gallery.copyWith(organizationQueue: LibraryOrganizationQueue.pending)
        : gallery;
    return LibraryReviewBrowseState(
      query: query,
      selection: GallerySelection.empty(""),
      isSelecting: false,
    );
  }

  void begin(LibraryReviewBrowseState target) {
    _opening = target;
    _failure = null;
  }

  void admit(BigInt boundary) {
    if (!needsAdmission) return;
    _opening = _opening?.adjusted(
      (query) => query.copyWith(newSinceAdmission: boundary),
    );
  }

  void fail(String message) {
    final target = _opening;
    if (target == null) return;
    _failure = LibraryQueryFailed(
      requestedQuery: target.query,
      message: message,
    );
  }

  void cancel() {
    _opening = null;
    _failure = null;
  }

  void clear() {
    cancel();
    _retained = null;
    _retiredScope = null;
  }

  LibraryGalleryQuery adjustQuery(
    LibraryGalleryQuery query,
    LibraryGalleryQuery Function(LibraryGalleryQuery) update,
  ) {
    final next = update(query);
    return workspace == LibraryWorkspace.quality
        ? LibraryQualityScope.retain(query, next)
        : next;
  }

  void updateScopes(LibraryGalleryQuery Function(LibraryGalleryQuery) update) {
    LibraryGalleryQuery adjust(LibraryGalleryQuery query) =>
        adjustQuery(query, update);
    _retained = _retained?.adjusted(adjust);
    _opening = _opening?.adjusted(adjust);
    if (_failure case final failure?) fail(failure.message);
  }

  void retireWhere(
    bool Function(LibraryGalleryQuery) matches, {
    LibraryGalleryQuery? displayed,
  }) {
    // The old rows may still be visible until the replacement read publishes.
    if (displayed != null && matches(displayed)) _retiredScope = matches;
    final retained = _retained;
    final opening = _opening;
    if (retained != null && matches(retained.query)) _retained = null;
    if (opening != null && matches(opening.query)) cancel();
  }
}
