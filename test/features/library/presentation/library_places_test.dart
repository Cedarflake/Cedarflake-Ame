import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/library_places.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/application/ports/library_place_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_metadata_filter.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_place.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_places_dialog.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";

void main() {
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
      await tester.runAsync(
        () => rootBundle.loadString("assets/map/land.json"),
      );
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
  Future<bool> enabled(LibraryPhotoIndex kind) async => false;
  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      LibraryIndexProgress(
        LibraryIndexStage.off,
        cursor: revision,
        total: 2,
        completed: 2,
      );
  LibraryPlace area(int id) => (
    id: id,
    center: (latitudeE5: 0, longitudeE5: id * 4000000),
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
