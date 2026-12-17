import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_asset.dart";
import "../domain/library_place.dart";
import "library_photo_index_controller.dart";
import "ports/library_place_reader.dart";

final libraryPlacesProvider = Provider<LibraryPlaces?>((_) => null);

class LibraryPlaces {
  const LibraryPlaces(this.index, this._reader);

  final LibraryPhotoIndexController index;
  final LibraryPlaceReader _reader;

  Future<LibraryPlacePage> page({required int cursor, required int offset}) =>
      _reader.page(cursor: cursor, offset: offset);

  Future<LibraryCoordinates?> coordinates(LibraryAsset asset) async {
    final erased = index.erased;
    final value = await _reader.coordinates(
      asset.locationId,
      asset.sourceGeneration,
    );
    return erased == index.erased ? value : null;
  }
}
