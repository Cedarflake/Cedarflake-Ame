import "dart:async";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart";
import "../../features/library/adapters/rust/rust_library_photo_index.dart";
import "../../features/library/adapters/rust/rust_library_people.dart";
import "../../features/library/adapters/rust/rust_library_places.dart";
import "../../features/library/application/library_controller.dart";
import "../../features/library/application/library_foreground_reads.dart";
import "../../features/library/application/library_people.dart";
import "../../features/library/application/library_photo_index_controller.dart";
import "../../features/library/application/library_places.dart";
import "../../features/library/domain/library_photo_index.dart";

class LibraryPhotoIndexBindings {
  final _indexes = {
    for (final kind in LibraryPhotoIndex.values)
      kind: LibraryPhotoIndexController(
        const RustLibraryPhotoIndex(),
        kind,
        libraryForegroundReads,
      ),
  };
  ProviderSubscription<BigInt?>? _changes;
  List<Override> get overrides => [
    libraryTextIndexProvider.overrideWithValue(
      _indexes[LibraryPhotoIndex.text],
    ),
    libraryPeopleProvider.overrideWithValue(
      LibraryPeople(
        _indexes[LibraryPhotoIndex.people]!,
        const RustLibraryPeople(),
      ),
    ),
    libraryPlacesProvider.overrideWithValue(
      LibraryPlaces(
        _indexes[LibraryPhotoIndex.places]!,
        const RustLibraryPlaces(),
      ),
    ),
    libraryQualityIndexProvider.overrideWithValue(
      _indexes[LibraryPhotoIndex.quality],
    ),
  ];
  List<ProviderListenable<Object?>> get requirements => [
    libraryTextIndexProvider,
    libraryQualityIndexProvider,
    libraryPeopleProvider,
    libraryPlacesProvider,
  ];
  void attach(ProviderContainer container) {
    _changes = container.listen(
      libraryControllerProvider.select((state) => state.catalogRevision),
      (_, _) {
        for (final index in _indexes.values) {
          index.catalogChanged();
        }
      },
    );
    for (final index in _indexes.values) {
      unawaited(index.restore());
    }
  }

  void memoryPressure() {
    for (final index in _indexes.values) {
      index.memoryPressure();
    }
  }

  void setSuspended(bool value) {
    for (final index in _indexes.values) {
      index.setSuspended(value);
    }
  }

  Future<void> close() async {
    _changes?.close();
    await Future.wait(_indexes.values.map((index) => index.close()));
    for (final index in _indexes.values) {
      index.dispose();
    }
  }
}
