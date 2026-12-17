sealed class LibraryGalleryCollection {
  const LibraryGalleryCollection();

  LibraryGalleryCollection get source => this;

  const factory LibraryGalleryCollection.library() = LibraryAllCollection;
  const factory LibraryGalleryCollection.favorites() =
      LibraryFavoritesCollection;
  const factory LibraryGalleryCollection.album(String albumId) =
      LibraryAlbumCollection;
  const factory LibraryGalleryCollection.smartAlbum({
    String? categoryId,
    LibraryClassificationReviewFilter review,
  }) = LibrarySmartAlbumCollection;
  const factory LibraryGalleryCollection.onThisDay({
    required String today,
    int? year,
    bool skipScreenshots,
    List<String> excludedRoots,
    List<String> hiddenAssets,
  }) = LibraryOnThisDayCollection;

  @override
  bool operator ==(Object other) => switch ((this, other)) {
    (LibraryRuleCollection a, LibraryRuleCollection b) =>
      a.album == b.album &&
          a.source == b.source &&
          a.description == b.description,
    (LibraryAllCollection(), LibraryAllCollection()) => true,
    (LibraryFavoritesCollection(), LibraryFavoritesCollection()) => true,
    (LibraryPeopleCollection(), LibraryPeopleCollection()) => true,
    (LibraryPlacesCollection(), LibraryPlacesCollection()) => true,
    (LibraryPersonCollection a, LibraryPersonCollection b) =>
      a.personId == b.personId && a.cursor == b.cursor,
    (LibraryOnThisDayCollection a, LibraryOnThisDayCollection b) =>
      a.today == b.today &&
          a.year == b.year &&
          a.skipScreenshots == b.skipScreenshots &&
          _sameIds(a.excludedRoots, b.excludedRoots) &&
          _sameIds(a.hiddenAssets, b.hiddenAssets),
    (
      LibraryAlbumCollection(:final albumId),
      LibraryAlbumCollection(albumId: final otherId),
    ) =>
      albumId == otherId,
    (
      LibrarySmartAlbumCollection(:final categoryId, :final review),
      LibrarySmartAlbumCollection(
        categoryId: final otherId,
        review: final otherReview,
      ),
    ) =>
      categoryId == otherId && review == otherReview,
    _ => false,
  };

  @override
  int get hashCode => switch (this) {
    LibraryAllCollection() => runtimeType.hashCode,
    LibraryFavoritesCollection() => runtimeType.hashCode,
    LibraryPlacesCollection() ||
    LibraryPeopleCollection() => runtimeType.hashCode,
    LibraryPersonCollection(:final personId, :final cursor) => Object.hash(
      runtimeType,
      personId,
      cursor,
    ),
    LibraryOnThisDayCollection(
      :final today,
      :final year,
      :final skipScreenshots,
      :final excludedRoots,
      :final hiddenAssets,
    ) =>
      Object.hash(
        runtimeType,
        today,
        year,
        skipScreenshots,
        Object.hashAll(excludedRoots),
        Object.hashAll(hiddenAssets),
      ),
    LibraryRuleCollection(:final album, :final source, :final description) =>
      Object.hash(runtimeType, album, source, description),
    LibraryAlbumCollection(:final albumId) => Object.hash(runtimeType, albumId),
    LibrarySmartAlbumCollection(:final categoryId, :final review) =>
      Object.hash(runtimeType, categoryId, review),
  };
}

final class LibraryAllCollection extends LibraryGalleryCollection {
  const LibraryAllCollection();
}

final class LibraryFavoritesCollection extends LibraryGalleryCollection {
  const LibraryFavoritesCollection();
}

/// Albums presents the map. The existing metadata filter owns the selected area.
final class LibraryPlacesCollection extends LibraryGalleryCollection {
  const LibraryPlacesCollection();

  @override
  LibraryGalleryCollection get source => const LibraryAllCollection();
}

sealed class LibraryPeopleScope extends LibraryGalleryCollection {
  const LibraryPeopleScope();
}

final class LibraryPeopleCollection extends LibraryPeopleScope {
  const LibraryPeopleCollection();
}

final class LibraryPersonCollection extends LibraryPeopleScope {
  const LibraryPersonCollection({required this.personId, required this.cursor});

  final int personId;
  final int cursor;
}

final class LibraryOnThisDayCollection extends LibraryGalleryCollection {
  const LibraryOnThisDayCollection({
    required this.today,
    this.year,
    this.skipScreenshots = true,
    this.excludedRoots = const [],
    this.hiddenAssets = const [],
  });

  final String today;
  final int? year;
  final bool skipScreenshots;
  final List<String> excludedRoots;
  final List<String> hiddenAssets;

  LibraryOnThisDayCollection forYear(int? value) => value == year
      ? this
      : LibraryOnThisDayCollection(
          today: today,
          year: value,
          skipScreenshots: skipScreenshots,
          excludedRoots: excludedRoots,
          hiddenAssets: hiddenAssets,
        );
}

bool _sameIds(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

final class LibraryAlbumCollection extends LibraryGalleryCollection {
  const LibraryAlbumCollection(this.albumId);

  final String albumId;
}

enum LibraryClassificationReviewFilter { all, pending, confirmed }

final class LibrarySmartAlbumCollection extends LibraryGalleryCollection {
  const LibrarySmartAlbumCollection({
    this.categoryId,
    this.review = LibraryClassificationReviewFilter.all,
  });

  final String? categoryId;
  final LibraryClassificationReviewFilter review;
}

typedef LibraryRuleAlbum = ({BigInt id, BigInt revision, String name});

final class LibraryRuleCollection extends LibraryGalleryCollection {
  const LibraryRuleCollection(this.album, this.source, this.description);
  final LibraryRuleAlbum album;
  @override
  final LibraryGalleryCollection source;
  final String? description;
}
