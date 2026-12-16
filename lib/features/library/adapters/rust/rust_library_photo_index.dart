import "../../../../src/rust/api/photo_index.dart" as native;
import "../../../../src/rust/domain/photo_index.dart" as model;
import "../../application/ports/library_photo_index_service.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_metadata_filter.dart";

class RustLibraryPhotoIndex implements LibraryPhotoIndexService {
  const RustLibraryPhotoIndex();

  model.PhotoIndexKind _kind(LibraryPhotoIndex kind) => switch (kind) {
    LibraryPhotoIndex.text => model.PhotoIndexKind.text,
    LibraryPhotoIndex.quality => model.PhotoIndexKind.quality,
    LibraryPhotoIndex.places => model.PhotoIndexKind.places,
    LibraryPhotoIndex.people => model.PhotoIndexKind.people,
  };
  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      _progress(await native.photoIndexCounts(kind: _kind(kind)));
  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async {
    final config = await native.photoIndexConfiguration(kind: _kind(kind));
    return (enabled: config.enabled, bundled: config.bundled);
  }

  @override
  Future<bool> needsDownload(LibraryPhotoIndex kind) =>
      native.photoIndexNeedsDownload(kind: _kind(kind));
  @override
  Future<LibraryIndexJob> start(
    LibraryPhotoIndex kind, {
    required bool enable,
    bool download = false,
    required bool retry,
  }) async => _Job(
    await native.startPhotoIndex(
      kind: _kind(kind),
      activation: !enable
          ? model.PhotoIndexActivation.resume
          : download
          ? model.PhotoIndexActivation.downloadAndEnable
          : model.PhotoIndexActivation.enable,
      retry: retry,
    ),
  );

  @override
  Future<void> disable(LibraryPhotoIndex kind, {required bool clear}) =>
      native.disablePhotoIndex(kind: _kind(kind), clear: clear);

  @override
  Future<LibraryPhotoText?> text(String location, BigInt generation) async {
    final data = await native.loadPhotoText(
      location: location,
      generation: generation,
    );
    if (data == null) return null;
    return (
      lines: [
        for (final line in data.lines)
          LibraryPhotoLine(
            text: line.text,
            left: line.left,
            top: line.top,
            right: line.right,
            bottom: line.bottom,
          ),
      ],
      skipped: data.issue != null,
    );
  }
}

class _Job implements LibraryIndexJob {
  _Job(this._native);
  final native.DesktopPhotoIndex _native;
  @override
  Future<LibraryIndexProgress> progress({required bool foregroundBusy}) async =>
      _progress(await _native.progress(foregroundBusy: foregroundBusy));
  @override
  Future<void> prioritize(String location) =>
      _native.prioritize(location: location);
  @override
  Future<void> close() async {
    try {
      await _native.close();
    } finally {
      _native.dispose();
    }
  }
}

LibraryIndexProgress _progress(model.PhotoIndexProgress data) {
  final stage = switch (data.stage) {
    model.PhotoIndexStage.preparing => LibraryIndexStage.preparing,
    model.PhotoIndexStage.downloading => LibraryIndexStage.downloading,
    model.PhotoIndexStage.reading => LibraryIndexStage.reading,
    model.PhotoIndexStage.waiting => LibraryIndexStage.waiting,
    model.PhotoIndexStage.finished => LibraryIndexStage.finished,
    model.PhotoIndexStage.cancelled => LibraryIndexStage.off,
    model.PhotoIndexStage.failed => LibraryIndexStage.failed,
  };
  return LibraryIndexProgress(
    stage,
    completed: data.completed.toInt(),
    total: data.total.toInt(),
    skipped: data.skipped.toInt(),
    cursor: data.cursor.toInt(),
    qualityCounts: switch (data.qualityCounts) {
      final counts? => Map.unmodifiable({
        LibraryQualityIssue.softFocus: counts.softFocus.toInt(),
        LibraryQualityIssue.underexposed: counts.underexposed.toInt(),
        LibraryQualityIssue.overexposed: counts.overexposed.toInt(),
        LibraryQualityIssue.small: counts.small.toInt(),
      }),
      null => const {},
    },
    hasRecords: data.hasRecords,
    downloaded: data.downloadedBytes.toInt(),
    packageSize: data.packageBytes.toInt(),
  );
}
