import "package:cedarflake_ame/features/library/adapters/rust/library_gallery_collection_mapping.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_rule_albums.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "the year is part of a memory scope and survives native translation",
    () {
      const scope = LibraryOnThisDayCollection(
        today: "2028-02-29",
        hiddenAssets: ["one"],
        excludedRoots: ["two"],
      );
      final selected = scope.forYear(2024);
      expect(mapRustCollection(mapLibraryCollection(selected)), selected);
      expect({scope, selected, scope.forYear(2020)}, hasLength(3));
      expect(selected.forYear(null), scope);
    },
  );
  test("person membership has a cutoff and cannot be saved as a rule", () {
    const first = LibraryPersonCollection(personId: 2, cursor: 17);
    const later = LibraryPersonCollection(personId: 2, cursor: 18);
    const other = LibraryPersonCollection(personId: 3, cursor: 17);
    expect(mapRustCollection(mapLibraryCollection(first)), first);
    expect({first, later, other}, hasLength(3));
    expect(
      LibraryRuleCriteria.capture(const LibraryGalleryQuery(collection: first)),
      isNull,
    );
  });

  test("smart-album category and review scope survive native translation", () {
    final collections = <LibraryGalleryCollection>{};
    for (final category in [null, "drawing", "photo"]) {
      for (final review in LibraryClassificationReviewFilter.values) {
        final collection = LibrarySmartAlbumCollection(
          categoryId: category,
          review: review,
        );
        expect(mapRustCollection(mapLibraryCollection(collection)), collection);
        expect(collections.add(collection), isTrue);
        expect(
          LibraryGalleryQuery(collection: collection).foldsDuplicates,
          isTrue,
        );
      }
    }
    expect(collections, hasLength(9));
    for (final collection in <LibraryGalleryCollection>[
      const LibraryAllCollection(),
      const LibraryFavoritesCollection(),
      const LibraryAlbumCollection("manual"),
    ]) {
      expect(mapRustCollection(mapLibraryCollection(collection)), collection);
      expect(collections.contains(collection), isFalse);
    }
  });
}
