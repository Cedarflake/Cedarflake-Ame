import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";

/// This destination counts each file once per matching issue, independently of
/// the gallery's folders, album scope and preference for merging copies.
abstract final class LibraryQualityScope {
  static LibraryGalleryQuery open({
    required LibraryGalleryQuery base,
    required LibraryIndexProgress progress,
    LibraryGalleryQuery? previous,
  }) {
    final issue =
        previous?.metadataFilter.quality?.issue ?? firstIssue(progress);
    final sort = previous ?? base;
    return LibraryGalleryQuery(
      duplicateMode: LibraryGalleryDuplicateMode.all,
      sortKey: sort.sortKey,
      sortDirection: sort.sortDirection,
      metadataFilter: LibraryMetadataFilter(
        quality: (issue: issue, cursor: progress.cursor),
      ),
    );
  }

  static LibraryQualityIssue firstIssue(LibraryIndexProgress progress) =>
      LibraryQualityIssue.values.firstWhere(
        (issue) => (progress.qualityCounts[issue] ?? 0) > 0,
        orElse: () => LibraryQualityIssue.softFocus,
      );

  static LibraryGalleryQuery choose(
    LibraryGalleryQuery current,
    LibraryQualityIssue issue,
    int cursor,
  ) => current.copyWith(
    duplicateMode: LibraryGalleryDuplicateMode.all,
    metadataFilter: LibraryMetadataFilter(
      quality: (issue: issue, cursor: cursor),
    ),
  );

  static LibraryGalleryQuery retain(
    LibraryGalleryQuery before,
    LibraryGalleryQuery after,
  ) {
    final last = before.metadataFilter.quality;
    if (last == null) return before;
    if (after.metadataFilter.quality == null) {
      return choose(before, last.issue, 0);
    }
    return before;
  }
}
