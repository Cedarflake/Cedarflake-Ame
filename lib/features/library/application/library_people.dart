import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_people.dart";
import "library_photo_index_controller.dart";
import "ports/library_people_store.dart";

final libraryPeopleProvider = Provider<LibraryPeople?>((_) => null);

class LibraryPeople {
  const LibraryPeople(this.index, this._store);

  final LibraryPhotoIndexController index;
  final LibraryPeopleStore _store;

  Future<LibraryPeoplePage> page({required int cursor, required int offset}) =>
      _store.page(cursor: cursor, offset: offset);

  Future<LibraryPerson> rename(LibraryPerson person, String input) async {
    final name = input.trim();
    if (name == person.name) return person;
    final revision = await _store.rename(
      id: person.id,
      revision: person.revision,
      name: name,
    );
    return person.renamed(name, revision);
  }
}

// Keep the current name out of saved queries, filters and navigation history.
typedef LibraryPersonLabel = ({int id, String name});
final libraryPersonHeadingProvider =
    NotifierProvider<LibraryPersonHeading, LibraryPersonLabel?>(
      LibraryPersonHeading.new,
    );

class LibraryPersonHeading extends Notifier<LibraryPersonLabel?> {
  @override
  LibraryPersonLabel? build() {
    final index = ref.watch(libraryPeopleProvider)?.index;
    if (index != null) {
      var erased = index.erased;
      void changed() {
        if (erased == index.erased) return;
        erased = index.erased;
        state = null;
      }

      index.addListener(changed);
      ref.onDispose(() => index.removeListener(changed));
    }
    return null;
  }

  void show(LibraryPerson person) => state = (id: person.id, name: person.name);
  void renamed(LibraryPerson person) {
    if (state?.id == person.id) show(person);
  }
}
