import "../../../app/presentation/ame_localizations.dart";
import "../domain/library_place.dart";

String formatLibraryCoordinates(LibraryCoordinates point, {int digits = 5}) {
  String degrees(int value) => "${(value / 100000).toStringAsFixed(digits)}°";
  return "${degrees(point.latitudeE5)}, ${degrees(point.longitudeE5)}";
}

String libraryPlaceLabel(AppLocalizations strings, LibraryPlace place) {
  if (place.english.isEmpty) {
    return formatLibraryCoordinates(place.center, digits: 2);
  }
  final name = switch (strings.localeName.split("_").first) {
    "zh" when place.chinese.isNotEmpty => place.chinese,
    "ja" when place.japanese.isNotEmpty => place.japanese,
    _ => place.english,
  };
  return strings.placeNear(name);
}
