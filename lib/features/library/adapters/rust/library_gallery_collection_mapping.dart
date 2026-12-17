import "../../../../src/rust/domain.dart" as rust;
import "../../../../src/rust/domain/classification_review.dart"
    as classification;
import "../../domain/library_gallery_collection.dart";

rust.GalleryCollection mapLibraryCollection(LibraryGalleryCollection value) =>
    switch (value) {
      LibraryRuleCollection(:final source) => mapLibraryCollection(source),
      LibraryAllCollection() ||
      LibraryPlacesCollection() ||
      LibraryPeopleCollection() => const rust.GalleryCollection.library_(),
      LibraryFavoritesCollection() => const rust.GalleryCollection.favorites(),
      LibraryPersonCollection(:final personId, :final cursor) =>
        rust.GalleryCollection.person(
          personId: BigInt.from(personId),
          cursor: BigInt.from(cursor),
        ),
      LibraryOnThisDayCollection(
        :final today,
        :final year,
        :final skipScreenshots,
        :final excludedRoots,
        :final hiddenAssets,
      ) =>
        rust.GalleryCollection.onThisDay(
          today: today,
          year: year,
          skipScreenshots: skipScreenshots,
          excludedRoots: excludedRoots,
          hiddenAssets: hiddenAssets,
        ),
      LibraryAlbumCollection(:final albumId) => rust.GalleryCollection.album(
        albumId: albumId,
      ),
      LibrarySmartAlbumCollection(:final categoryId, :final review) =>
        rust.GalleryCollection.smartAlbum(
          categoryId: categoryId,
          review: switch (review) {
            LibraryClassificationReviewFilter.all =>
              classification.ClassificationReviewFilter.all,
            LibraryClassificationReviewFilter.pending =>
              classification.ClassificationReviewFilter.pending,
            LibraryClassificationReviewFilter.confirmed =>
              classification.ClassificationReviewFilter.confirmed,
          },
        ),
    };

LibraryGalleryCollection mapRustCollection(rust.GalleryCollection value) =>
    switch (value) {
      rust.GalleryCollection_Library() => const LibraryAllCollection(),
      rust.GalleryCollection_Favorites() => const LibraryFavoritesCollection(),
      rust.GalleryCollection_Person(:final personId, :final cursor) =>
        LibraryPersonCollection(
          personId: personId.toInt(),
          cursor: cursor.toInt(),
        ),
      rust.GalleryCollection_OnThisDay(
        :final today,
        :final year,
        :final skipScreenshots,
        :final excludedRoots,
        :final hiddenAssets,
      ) =>
        LibraryOnThisDayCollection(
          today: today,
          year: year,
          skipScreenshots: skipScreenshots,
          excludedRoots: List.unmodifiable(excludedRoots),
          hiddenAssets: List.unmodifiable(hiddenAssets),
        ),
      rust.GalleryCollection_Album(:final albumId) => LibraryAlbumCollection(
        albumId,
      ),
      rust.GalleryCollection_SmartAlbum(:final categoryId, :final review) =>
        LibrarySmartAlbumCollection(
          categoryId: categoryId,
          review: switch (review) {
            classification.ClassificationReviewFilter.all =>
              LibraryClassificationReviewFilter.all,
            classification.ClassificationReviewFilter.pending =>
              LibraryClassificationReviewFilter.pending,
            classification.ClassificationReviewFilter.confirmed =>
              LibraryClassificationReviewFilter.confirmed,
          },
        ),
    };
