import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/library_places.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/application/ports/library_place_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_rule_albums.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_place_camera.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_place.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_places_dialog.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_place_geography.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";

void main() {
  test("a local camera fits nearby pins while keeping room for controls", () {
    final reader = _Reader();
    const size = Size(504, 252);
    final groups = [
      for (final (i, center) in [
        (latitudeE5: 3067195, longitudeE5: 10406807),
        (latitudeE5: 3243000, longitudeE5: 10587001),
        (latitudeE5: 2654999, longitudeE5: 10173001),
      ].indexed)
        (area: reader.area(i, center: center), files: 1),
    ];
    final view = LibraryPlaceCamera.fit(size, groups);
    expect(view.getMaxScaleOnAxis(), greaterThan(10));
    for (final group in groups) {
      final point = MatrixUtils.transformPoint(
        view,
        LibraryPlaceCamera.project(group.area.center, size),
      );
      expect(point.dx, inInclusiveRange(20, size.width - 20));
      expect(point.dy, inInclusiveRange(30, size.height - 48));
    }
    final single = LibraryPlaceCamera.fit(size, [groups.first]);
    expect(
      single.getMaxScaleOnAxis(),
      inInclusiveRange(1, LibraryPlaceCamera.maxScale),
    );
    expect(LibraryPlaceCamera.fit(size, []), Matrix4.identity());
  });

  test(
    "location rules replay on the library and do not leak out of Places",
    () {
      final place = (area: _Reader().area(1), cursor: 8);
      final current = LibraryGalleryQuery(
        collection: const LibraryPlacesCollection(),
        metadataFilter: LibraryMetadataFilter(place: place),
      );
      final saved = LibraryRuleCriteria.capture(current)!.query;
      expect(saved.collection, const LibraryAllCollection());
      expect(saved.metadataFilter.place, place);
      final favorites = current.copyWith(
        collection: const LibraryFavoritesCollection(),
      );
      final target = LibraryRuleCriteria.scopeAfterLeaving(current, favorites)!;
      expect(target.collection, const LibraryFavoritesCollection());
      expect(target.metadataFilter.place, isNull);
    },
  );

  testWidgets(
    "the selected map pin keeps its observation boundary and the other filters",
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1160, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final activity = LibraryForegroundReads();
      final reader = _Reader();
      final index = LibraryPhotoIndexController(
        reader,
        LibraryPhotoIndex.places,
        activity,
      );
      await tester.runAsync(LibraryPlaceGeography.load);
      try {
        const current = LibraryMetadataFilter(extensions: ["png"]);
        LibraryMetadataFilter? selected;
        await tester.pumpWidget(
          LocalizedTestApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    selected = await showLibraryPlaces(
                      context,
                      LibraryPlaces(index, reader),
                      filter: current,
                    );
                  },
                  child: const Icon(Icons.map),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.map));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(() async {
          await Future<void>.value();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const ValueKey("pin-2")));
        await tester.pumpAndSettle();
        final viewer = find.byKey(const Key("places-map"));
        final transform = tester
            .widget<InteractiveViewer>(viewer)
            .transformationController!;
        transform.value = Matrix4.diagonal3Values(2, 2, 1);
        await tester.binding.setSurfaceSize(const Size(840, 720));
        await tester.pump();
        expect(
          tester
              .widget<InteractiveViewer>(viewer)
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          2,
        );
        reader.revision++;
        await tester.tap(find.byKey(const Key("place-apply")));
        await tester.pumpAndSettle();
        expect(
          selected,
          current.copyWith(place: (area: reader.area(2), cursor: 8)),
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await index.close();
        index.dispose();
        activity.dispose();
      }
    },
  );
}

class _Reader extends Fake
    implements LibraryPhotoIndexService, LibraryPlaceReader {
  int revision = 8;
  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: false, bundled: false);
  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      LibraryIndexProgress(
        LibraryIndexStage.off,
        cursor: revision,
        total: 2,
        completed: 2,
      );
  LibraryPlace area(int id, {LibraryCoordinates? center}) => (
    id: id,
    center: center ?? (latitudeE5: 0, longitudeE5: id * 4000000),
    english: "Place $id",
    chinese: "",
    japanese: "",
  );
  @override
  Future<LibraryPlacePage> page({
    required int cursor,
    required int offset,
  }) async => (
    groups: [
      for (final id in [1, 2]) (area: area(id), files: 1),
    ],
    nextOffset: null,
  );
}
