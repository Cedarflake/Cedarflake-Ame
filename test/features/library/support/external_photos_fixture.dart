import "dart:async";

import "package:cedarflake_ame/features/library/application/ports/external_photos.dart";
import "package:cedarflake_ame/features/library/application/ports/library_source_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_asset.dart";

import "../../../support/duplicate_review_fixtures.dart";

class ExternalPhotosFixture implements ExternalPhotos, LibrarySourceReader {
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
