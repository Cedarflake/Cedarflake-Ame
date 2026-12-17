import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";
import "library_photo_index_controller.dart";

final libraryIndexErasedProvider = Provider.autoDispose
    .family<int, LibraryPhotoIndexController>((ref, index) {
      final erased = index.erased;
      void changed() {
        if (index.erased != erased) ref.invalidateSelf();
      }

      index.addListener(changed);
      ref.onDispose(() => index.removeListener(changed));
      return erased;
    });

extension LibraryIndexFilters on LibraryGalleryQuery {
  LibraryGalleryQuery withoutIndex(LibraryPhotoIndex kind) {
    // Saved rules keep their conditions when local results are removed.
    if (collection is LibraryRuleCollection) return this;
    final filter = switch (kind) {
      LibraryPhotoIndex.text => metadataFilter.copyWith(imageText: ""),
      LibraryPhotoIndex.quality => metadataFilter.copyWith(clearQuality: true),
      LibraryPhotoIndex.places => metadataFilter.copyWith(clearPlace: true),
      LibraryPhotoIndex.people => metadataFilter,
    };
    return filter == metadataFilter ? this : copyWith(metadataFilter: filter);
  }
}
