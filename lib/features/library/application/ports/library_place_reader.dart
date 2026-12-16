import "../../domain/library_place.dart";

abstract interface class LibraryPlaceReader {
  Future<LibraryPlacePage> page({required int cursor, required int offset});
  Future<LibraryCoordinates?> coordinates(String location, BigInt generation);
}
