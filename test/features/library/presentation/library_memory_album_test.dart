import "dart:async";

import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_slideshow.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_memory_album.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/localized_test_app.dart";
import "../support/album_cover_fixture.dart";

void main() {
  testWidgets(
    "memory waits for the timeline and distinguishes errors from no photos",
    (tester) async {
      const scope = LibraryOnThisDayCollection(today: "2026-12-17");
      final state = LibraryState(
        catalogRevision: BigInt.one,
        queryId: "today",
        query: const LibraryGalleryQuery(collection: scope),
        assets: const [],
      );
      final empty = find.byKey(const Key("library-memory-empty"));
      const failure = Text("temporary read failure");
      Future<void> show(LibraryState value, {Widget? error}) async {
        await tester.pumpWidget(
          ProviderScope(
            child: LocalizedTestApp(
              home: Scaffold(
                body: LibraryMemoryAlbum(
                  state: value,
                  collection: scope,
                  failure: error,
                  onOpen: (_, {entryId, playback}) => fail("no year to open"),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await show(state.copyWith(isLoadingTimeline: true));
      expect(empty, findsNothing);
      await show(state, error: failure);
      expect(find.byWidget(failure), findsOneWidget);
      expect(empty, findsNothing);
      await show(
        state.copyWith(
          timeline: LibraryTimeline(
            revision: BigInt.one,
            queryId: "today",
            totalItems: 0,
            buckets: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byWidget(failure), findsNothing);
      expect(empty, findsOneWidget);
    },
  );

  testWidgets(
    "years use bounded cover reads and dispatch the selected year for viewing and playback",
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 700);
      addTearDown(tester.view.reset);
      const scope = LibraryOnThisDayCollection(
        today: "2026-12-17",
        hiddenAssets: ["hidden"],
      );
      final catalog = _Catalog();
      final state = LibraryState(
        catalogRevision: BigInt.one,
        queryId: "today",
        query: const LibraryGalleryQuery(collection: scope),
        assets: [reviewAsset("first")],
        timeline: LibraryTimeline(
          revision: BigInt.one,
          queryId: "today",
          totalItems: 20001,
          buckets: const [
            LibraryTimeBucket(
              monthKey: "2025-12",
              itemCount: 1,
              aspectRatioSum: 1,
            ),
            LibraryTimeBucket(
              monthKey: "2023-12",
              itemCount: 20000,
              aspectRatioSum: 20000,
            ),
          ],
        ),
      );
      final published = ValueNotifier(state);
      addTearDown(published.dispose);
      LibraryOnThisDayCollection? opened;
      LibraryPlaybackOptions? options;
      String? tapped;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryControllerProvider.overrideWith(AlbumCoverFixture.new),
          ],
          child: LocalizedTestApp(
            home: Scaffold(
              body: SizedBox(
                width: 610,
                child: ValueListenableBuilder(
                  valueListenable: published,
                  builder: (context, current, _) => LibraryMemoryAlbum(
                    state: current,
                    collection: scope,
                    onOpen: (year, {entryId, playback}) {
                      opened = year;
                      tapped = entryId;
                      options = playback;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("memory-recap-2025")), findsNothing);
      await tester.tap(find.byKey(const Key("memory-photo-first")));
      expect(opened, scope.forYear(2025));
      expect(tapped, "first");
      final older = find.byKey(const Key("memory-all-2023"));
      await tester.ensureVisible(older);
      await tester.pumpAndSettle();
      await tester.tap(older);
      expect(opened, scope.forYear(2023));
      expect(tapped, isNull);
      expect(options, isNull);
      expect(catalog.reads, [("2023-12", 0, 3)]);
      await tester.tap(find.byKey(const Key("memory-recap-2023")));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("memory-play")));
      await tester.pumpAndSettle();
      expect(opened, scope.forYear(2023));
      expect(options, isNotNull);
      expect(catalog.reads, hasLength(1));

      final visible = find.byKey(const Key("memory-photo-older-0"));
      expect(visible, findsOneWidget);
      final cover = tester.element(visible);
      final waiting = catalog.waitForCover = Completer<void>();
      published.value = state.copyWith(
        catalogRevision: BigInt.two,
        timeline: LibraryTimeline(
          revision: BigInt.two,
          queryId: state.queryId,
          totalItems: state.timeline!.totalItems,
          buckets: state.timeline!.buckets,
        ),
      );
      await tester.pump();
      expect(catalog.reads, hasLength(2));
      expect(tester.element(visible), same(cover));
      waiting.complete();
      await tester.pumpAndSettle();
      expect(visible, findsNothing);
      expect(find.byKey(const Key("memory-photo-updated-0")), findsOneWidget);
    },
  );
}

class _Catalog extends Fake implements LibraryCatalog {
  final reads = <(String?, int, int)>[];
  Completer<void>? waitForCover;
  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) async {
    reads.add((anchor.monthKey, anchor.itemOffset, maxItems));
    await waitForCover?.future;
    final prefix = anchor.revision == BigInt.one ? "older" : "updated";
    return LibrarySnapshot(
      catalogPath: "",
      revision: anchor.revision,
      queryId: anchor.queryId,
      roots: const [],
      assets: List.generate(maxItems, (i) => reviewAsset("$prefix-$i")),
    );
  }
}
