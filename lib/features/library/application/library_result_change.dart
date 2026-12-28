import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";
import "library_quality_scope.dart";

/// A notification may update a result, never select another workspace.
sealed class LibraryResultChange {
  const LibraryResultChange();
  LibraryGalleryQuery? target(LibraryGalleryQuery current);
  BigInt? requiredRevision(BigInt? published) => published;
}

final class LibraryCatalogChanged extends LibraryResultChange {
  const LibraryCatalogChanged(this.minimumRevision);

  final BigInt minimumRevision;

  @override
  BigInt requiredRevision(BigInt? published) =>
      published != null && published > minimumRevision
      ? published
      : minimumRevision;

  @override
  LibraryGalleryQuery target(LibraryGalleryQuery current) => current;
}

final class LibraryQualityAdvanced extends LibraryResultChange {
  const LibraryQualityAdvanced(this.scope, this.progress);

  final LibraryGalleryQuery scope;
  final LibraryIndexProgress progress;

  static bool canPublish(
    LibraryQualityFilter previous,
    LibraryIndexProgress progress,
  ) {
    // A failed pass may have committed photos since the last progress poll.
    // Only a successful recount or clear can move the boundary backwards.
    if (progress.stage == LibraryIndexStage.failed) {
      return progress.completed > 0 && progress.cursor > previous.cursor;
    }
    return progress.cursor != previous.cursor;
  }

  @override
  LibraryGalleryQuery? target(LibraryGalleryQuery current) {
    if (scope != current) return null;
    final previous = current.metadataFilter.quality;
    if (previous == null || !canPublish(previous, progress)) return null;
    final issue = previous.cursor == 0
        ? LibraryQualityScope.firstIssue(progress)
        : previous.issue;
    return LibraryQualityScope.choose(current, issue, progress.cursor);
  }
}
