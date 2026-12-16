import "../../../../src/rust/api/photo_index.dart" as native;
import "../../application/ports/library_people_store.dart";
import "../../domain/library_people.dart";
import "library_asset_mapping.dart";

class RustLibraryPeople implements LibraryPeopleStore {
  const RustLibraryPeople();

  @override
  Future<LibraryPeoplePage> page({
    required int cursor,
    required int offset,
  }) async {
    final page = await native.loadPhotoPeople(
      cursor: BigInt.from(cursor),
      offset: offset,
    );
    return (
      people: List<LibraryPerson>.unmodifiable([
        for (final person in page.people)
          LibraryPerson(
            id: person.id.toInt(),
            revision: person.revision.toInt(),
            name: person.name,
            files: person.files.toInt(),
            cover: mapRustLibraryAsset(person.cover),
            bounds: (
              left: person.left,
              top: person.top,
              right: person.right,
              bottom: person.bottom,
            ),
          ),
      ]),
      nextOffset: page.nextOffset,
      hasRecords: page.hasRecords,
    );
  }

  @override
  Future<int> rename({
    required int id,
    required int revision,
    required String name,
  }) async {
    final result = await native.renamePhotoPerson(
      id: BigInt.from(id),
      revision: BigInt.from(revision),
      name: name,
    );
    return result.toInt();
  }
}
