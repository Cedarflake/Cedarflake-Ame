import "library_asset.dart";

class LibraryPerson {
  const LibraryPerson({
    required this.id,
    required this.revision,
    required this.name,
    required this.files,
    required this.cover,
    required this.bounds,
  });

  final int id;
  final int revision;
  final String name;
  final int files;
  final LibraryAsset cover;
  final ({double left, double top, double right, double bottom}) bounds;

  LibraryPerson renamed(String value, int version) => LibraryPerson(
    id: id,
    revision: version,
    name: value,
    files: files,
    cover: cover,
    bounds: bounds,
  );
}

typedef LibraryPeoplePage = ({
  List<LibraryPerson> people,
  int? nextOffset,
  bool hasRecords,
});
