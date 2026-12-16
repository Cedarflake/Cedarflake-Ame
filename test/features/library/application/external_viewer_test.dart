import "dart:async";

import "package:cedarflake_ame/features/library/application/external_viewer.dart";
import "package:cedarflake_ame/features/library/application/ports/external_photos.dart";
import "package:cedarflake_ame/features/library/application/ports/library_source_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_asset.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/duplicate_review_fixtures.dart";

void main() {
  test(
    "later shell activation retires both the old file and folder listing",
    () async {
      final reads = _Photos();
      final viewer = ExternalViewer(reads);
      addTearDown(viewer.dispose);
      viewer.open("one");
      viewer.open("two");
      viewer.open("three");
      reads.complete("one");
      reads.windows.single.complete(
        const ViewerNeighbors(
          paths: ["one", "old"],
          firstIndex: 0,
          selected: 0,
          total: 2,
        ),
      );
      await pumpEventQueue();
      expect(viewer.asset, isNull);
      expect(viewer.count, isNull);
      expect(reads.inspections.keys, ["one", "three"]);
      reads.complete("three");
      reads.windows.last.complete(
        const ViewerNeighbors(
          paths: ["two", "three"],
          firstIndex: 10,
          selected: 1,
          total: 12,
        ),
      );
      await pumpEventQueue();
      final last = viewer.asset!;
      expect(last.locationId, "three");
      expect(viewer.position, 12);
      viewer.step(-1);
      reads.complete("two");
      await pumpEventQueue();
      expect(viewer.asset!.locationId, "two");
      expect(
        () => viewer.acquire(last),
        throwsA(isA<LibrarySourceReadFailure>()),
      );
      expect(reads.sourceReads, 0);
    },
  );

  test(
    "a damaged neighbor is recoverable and a late read cannot revive a closed viewer",
    () async {
      final reads = _Photos();
      final viewer = ExternalViewer(reads);
      viewer.open("one");
      reads.windows.single.complete(
        const ViewerNeighbors(
          paths: ["one", "two", "three"],
          firstIndex: 0,
          selected: 0,
          total: 3,
        ),
      );
      reads.complete("one");
      await pumpEventQueue();
      viewer.step(1);
      reads.inspections["two"]!.completeError(StateError("unavailable"));
      await pumpEventQueue();
      expect(viewer.failed, isTrue);
      expect(viewer.asset, isNull);
      expect(viewer.hasNext, isTrue);
      viewer.step(1);
      viewer.dispose();
      reads.complete("three");
      await pumpEventQueue();
      expect(viewer.asset, isNull);
    },
  );
}

class _Photos implements ExternalPhotos, LibrarySourceReader {
  final inspections = <String, Completer<ExternalPhoto>>{};
  final windows = <Completer<ViewerNeighbors>>[];
  int sourceReads = 0;

  void complete(String id) =>
      inspections[id]!.complete((asset: reviewAsset(id), source: this));

  @override
  Future<ExternalPhoto> inspect(String path) {
    final task = Completer<ExternalPhoto>();
    inspections[path] = task;
    return task.future;
  }

  @override
  Future<ViewerNeighbors> neighbors(String path) {
    final task = Completer<ViewerNeighbors>();
    windows.add(task);
    return task.future;
  }

  @override
  Future<LibrarySourceReadLease> acquire(LibraryAsset asset) {
    sourceReads++;
    throw StateError("A superseded image reached the file reader");
  }
}
