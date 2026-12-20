import "dart:async";

import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_people.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_people_store.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_people.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_people_album.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/localized_test_app.dart";
import "../support/album_cover_fixture.dart";

void main() {
  testWidgets(
    "a people album keeps the selected person across index updates and opens the new cutoff on explicit selection",
    (tester) async {
      final activity = LibraryForegroundReads();
      final store = _Store();
      final index = LibraryPhotoIndexController(
        store,
        LibraryPhotoIndex.people,
        activity,
      );
      final people = LibraryPeople(index, store);
      LibraryPeopleScope scope = const LibraryPeopleCollection();
      final opened = <LibraryPersonCollection>[];
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              libraryControllerProvider.overrideWith(AlbumCoverFixture.new),
              libraryPeopleProvider.overrideWithValue(people),
            ],
            child: LocalizedTestApp(
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, change) => LibraryPeopleAlbum(
                    people: people,
                    collection: scope,
                    failure: null,
                    selecting: false,
                    header: const SizedBox.shrink(),
                    gallery: const SizedBox.expand(),
                    onSelect: (choice) => change(() {
                      opened.add(choice);
                      scope = choice;
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(opened, [const LibraryPersonCollection(personId: 1, cursor: 8)]);
        await tester.tap(find.byKey(const ValueKey("person-edit-2")));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key("person-name")), "Sam");
        final background = store.nextRead = Completer<void>();
        store.cursor = 9;
        await index.inspect();
        await tester.pump();
        expect(store.nextRead, isNull);
        await tester.tap(find.byKey(const Key("person-save")));
        await tester.pumpAndSettle();
        expect(store.names, {2: "Sam"});
        background.complete();
        await tester.pumpAndSettle();
        expect(find.text("Sam"), findsOneWidget);
        expect(opened, hasLength(1));
        await tester.tap(find.byKey(const ValueKey("person-2")));
        await tester.pumpAndSettle();
        expect(
          opened.last,
          const LibraryPersonCollection(personId: 2, cursor: 9),
        );
        expect(find.byKey(const Key("person-list")), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await index.close();
        index.dispose();
        activity.dispose();
      }
    },
  );
}

class _Store extends Fake
    implements LibraryPhotoIndexService, LibraryPeopleStore {
  int cursor = 8;
  Completer<void>? nextRead;
  final names = <int, String>{};
  @override
  Future<int> rename({
    required int id,
    required int revision,
    required String name,
  }) async {
    names[id] = name;
    return revision + 1;
  }

  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);
  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      LibraryIndexProgress(
        LibraryIndexStage.off,
        cursor: cursor,
        total: 2,
        completed: 2,
      );
  @override
  Future<LibraryPeoplePage> page({
    required int cursor,
    required int offset,
  }) async {
    final delay = nextRead;
    nextRead = null;
    final result = (
      people: [
        for (final id in (cursor == 8 ? [1, 2] : [2, 1]))
          LibraryPerson(
            id: id,
            revision: 1,
            name: names[id] ?? "",
            files: id,
            cover: reviewAsset("$id"),
            bounds: (left: 0, top: 0, right: 1, bottom: 1),
          ),
      ],
      nextOffset: null,
      hasRecords: true,
    );
    await delay?.future;
    return result;
  }
}
