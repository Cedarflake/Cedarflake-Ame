import "../../application/library_quality_scope.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_query_activity.dart";
import "gallery_selection.dart";
import "library_organization_mode.dart";

/// A suspended view holds navigation intent only. Rows and cursors belong to
/// the single published viewport, and live review authority stays with the mode.
class LibraryBrowseTarget {
  const LibraryBrowseTarget(this.browse, {this.ordinary});

  final LibraryReviewBrowseState browse;
  final LibraryReviewBrowseState? ordinary;

  LibraryGalleryQuery get query => browse.query;

  bool get needsAdmission =>
      ordinary != null && query.newSinceAdmission == null;

  bool uses(bool Function(LibraryGalleryQuery) matches) {
    final origin = ordinary;
    return matches(query) || (origin != null && matches(origin.query));
  }

  LibraryBrowseTarget adjusted(
    LibraryGalleryQuery Function(LibraryGalleryQuery) update,
  ) => LibraryBrowseTarget(
    browse.adjusted(update),
    ordinary: ordinary?.adjusted(update),
  );
}

/// Each workspace owns its last successful visit independently of the next
/// attempt. Cancelling or failing a read cannot overwrite the return position.
class LibraryBrowseSession {
  LibraryBrowseSession(this.workspace) : assert(workspace.isBrowsing);

  final LibraryWorkspace workspace;
  LibraryBrowseTarget? _retained;
  LibraryBrowseTarget? _opening;
  LibraryQueryFailed? _failure;

  LibraryQueryFailed? get failure => _failure;
  LibraryBrowseTarget? get opening => _opening;
  LibraryReviewBrowseState? get ordinary =>
      _retained?.ordinary ?? _retained?.browse;

  void suspend(
    LibraryReviewBrowseState current, {
    required LibraryReviewBrowseState? ordinary,
    required LibraryWorkspace destination,
  }) {
    if (workspace == LibraryWorkspace.review) {
      // Review takes its return scope from Gallery on each visit. Retaining
      // the old origin would retire an unrelated queue when that root is removed.
      _retained = ordinary == null ? null : LibraryBrowseTarget(current);
      return;
    }
    if (ordinary != null) {
      _retained = LibraryBrowseTarget(current, ordinary: ordinary);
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
    _retained = LibraryBrowseTarget(
      LibraryReviewBrowseState(
        query: current.query,
        selection: current.selection.clear(),
        isSelecting: false,
        position: keepPosition ? current.position : null,
      ),
    );
  }

  LibraryBrowseTarget destination(
    LibraryReviewBrowseState gallery,
    LibraryIndexProgress quality,
  ) {
    final opening = _opening;
    if (opening != null) return opening;
    final previous = _retained;
    if (workspace == LibraryWorkspace.quality) {
      final query = LibraryQualityScope.open(
        base: gallery.query,
        progress: quality,
        previous: previous?.query,
      );
      return LibraryBrowseTarget(
        LibraryReviewBrowseState(
          query: query,
          selection: GallerySelection.empty(""),
          isSelecting: false,
          position: previous?.query == query ? previous?.browse.position : null,
        ),
      );
    }
    if (workspace == LibraryWorkspace.review) {
      final queue =
          previous?.browse ??
          LibraryReviewBrowseState(
            query: gallery.query.copyWith(
              organizationQueue: LibraryOrganizationQueue.pending,
            ),
            selection: gallery.selection.clear(),
            isSelecting: false,
          );
      return LibraryBrowseTarget(queue, ordinary: gallery);
    }
    if (previous != null) return previous;
    return LibraryBrowseTarget(
      LibraryReviewBrowseState(
        query: gallery.query,
        selection: gallery.selection.clear(),
        isSelecting: false,
      ),
    );
  }

  void begin(LibraryBrowseTarget target) {
    _opening = target;
    _failure = null;
  }

  void admit(BigInt boundary) {
    final target = _opening;
    if (target == null || !target.needsAdmission) return;
    _opening = LibraryBrowseTarget(
      target.browse.adjusted(
        (query) => query.copyWith(newSinceAdmission: boundary),
      ),
      ordinary: target.ordinary,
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

  void retireWhere(bool Function(LibraryGalleryQuery) matches) {
    if (_retained?.uses(matches) == true) _retained = null;
    if (_opening?.uses(matches) == true) cancel();
  }
}
