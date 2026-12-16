import "../../domain/library_people.dart";

abstract interface class LibraryPeopleStore {
  Future<LibraryPeoplePage> page({required int cursor, required int offset});
  Future<int> rename({
    required int id,
    required int revision,
    required String name,
  });
}
