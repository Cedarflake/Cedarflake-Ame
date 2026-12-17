import "library_asset.dart";

typedef LibraryCoordinates = ({int latitudeE5, int longitudeE5});

typedef LibraryPlace = ({
  int id,
  LibraryCoordinates center,
  String english,
  String chinese,
  String japanese,
});

typedef LibraryPlaceFilter = ({LibraryPlace area, int cursor});
typedef LibraryPlaceGroup = ({
  LibraryPlace area,
  int files,
  LibraryAsset cover,
});
typedef LibraryPlacePage = ({List<LibraryPlaceGroup> groups, int? nextOffset});
