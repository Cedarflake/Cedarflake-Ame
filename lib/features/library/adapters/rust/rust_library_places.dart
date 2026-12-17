import "../../../../src/rust/api/photo_index.dart" as native;
import "../../../../src/rust/domain/photo_place.dart" as model;
import "../../application/ports/library_place_reader.dart";
import "../../domain/library_place.dart";
import "library_asset_mapping.dart";

LibraryCoordinates _point(model.PhotoCoordinates point) =>
    (latitudeE5: point.latitudeE5, longitudeE5: point.longitudeE5);

LibraryPlace mapRustPlace(model.PhotoPlace area) => (
  id: area.id,
  center: _point(area.center),
  english: area.english,
  chinese: area.chinese,
  japanese: area.japanese,
);

model.PlaceFilter mapLibraryPlaceFilter(LibraryPlaceFilter filter) {
  final area = filter.area;
  return model.PlaceFilter(
    area: model.PhotoPlace(
      id: area.id,
      center: model.PhotoCoordinates(
        latitudeE5: area.center.latitudeE5,
        longitudeE5: area.center.longitudeE5,
      ),
      english: area.english,
      chinese: area.chinese,
      japanese: area.japanese,
    ),
    cursor: BigInt.from(filter.cursor),
  );
}

class RustLibraryPlaces implements LibraryPlaceReader {
  const RustLibraryPlaces();

  @override
  Future<LibraryPlacePage> page({
    required int cursor,
    required int offset,
  }) async {
    final data = await native.loadPhotoPlaces(
      cursor: BigInt.from(cursor),
      offset: offset,
    );
    return (
      groups: [
        for (final item in data.groups)
          (
            area: mapRustPlace(item.area),
            files: item.files.toInt(),
            cover: mapRustLibraryAsset(item.cover),
          ),
      ],
      nextOffset: data.nextOffset,
    );
  }

  @override
  Future<LibraryCoordinates?> coordinates(
    String location,
    BigInt generation,
  ) async {
    final point = await native.loadPhotoCoordinates(
      location: location,
      generation: generation,
    );
    return point == null ? null : _point(point);
  }
}
