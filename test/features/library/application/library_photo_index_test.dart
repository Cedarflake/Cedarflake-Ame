import "dart:async";

import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_asset.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_photo_text_selection.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets(
    "opt in is explicit and pause joins the native job before erasing",
    (tester) async {
      final service = _Service();
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.text,
        activity,
      );
      await index.restore();
      index.catalogChanged();
      await tester.pump(const Duration(seconds: 3));
      expect(service.starts, isEmpty);
      service.missing = true;
      var prompts = 0;
      await index.requestEnable(showDownload: () => prompts++);
      expect(prompts, 1);
      expect(service.starts, isEmpty);
      expect(index.automatic, isFalse);
      final lease = activity.acquire();
      await index.enable(download: true);
      expect(index.status.stage, LibraryIndexStage.waiting);
      lease.close();
      await tester.pump(const Duration(seconds: 1));
      expect(service.starts, [true]);
      expect(service.downloads, [true]);
      await index.prioritize("selected");
      expect(service.job.urgent, "selected");
      final pausing = index.disable(clear: true);
      await tester.pump();
      expect(service.cleared, isFalse);
      expect(index.status.stage, LibraryIndexStage.stopping);
      service.job.retired.complete();
      await pausing;
      expect(service.cleared, isTrue);
      expect(index.erased, 1);
      expect(index.status.cursor, 0);
      index.catalogChanged();
      await tester.pump(const Duration(seconds: 3));
      expect(service.starts, [true]);
      service.missing = false;
      await index.requestEnable(showDownload: () => prompts++);
      expect(prompts, 1);
      expect(service.downloads, [true, false]);
      service.job.retired.complete();
      await index.close();
      index.dispose();
      activity.dispose();
    },
  );

  testWidgets(
    "catalog changes coalesce and background recovery never authorizes a download",
    (tester) async {
      final service = _Service()..installed = true;
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.text,
        activity,
      );
      await index.restore();
      await tester.pump(const Duration(seconds: 1));
      expect(service.starts, [false]);
      service.job.retired.complete();
      service.job.working = false;
      for (var i = 0; i < 12; i++) {
        index.catalogChanged();
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      expect(service.starts, [false, false]);
      service.job.retired.complete();
      await index.close();
      index.dispose();
      activity.dispose();
    },
  );

  testWidgets("a failed priority read and close still allow a fresh retry", (
    tester,
  ) async {
    final service = _Service();
    final activity = LibraryForegroundReads();
    final index = LibraryPhotoIndexController(
      service,
      LibraryPhotoIndex.text,
      activity,
    );
    await index.enable();
    service.job.failPriority = true;
    final priority = index.prioritize("selected");
    await tester.pump();
    service.job.retired.completeError(StateError("worker stopped"));
    await priority;
    expect(index.status.stage, LibraryIndexStage.failed);
    await index.enable(retry: true);
    expect(service.starts, [true, true]);
    expect(index.status.stage, LibraryIndexStage.reading);
    service.job.retired.complete();
    await index.close();
    index.dispose();
    activity.dispose();
  });

  test(
    "stale evidence cannot be copied from another generation or after clearing",
    () async {
      final service = _Service();
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.text,
        activity,
      );
      String? copy;
      final selection = LibraryPhotoTextSelection(index, (value) async {
        copy = value;
      });
      final stale = Completer<LibraryPhotoText?>();
      service.next = stale.future;
      selection.update(_photo(1), "cat");
      service.next = Future.value((
        lines: [_line("猫咪 A"), _line("cat"), _line("犬")],
        skipped: false,
      ));
      selection.update(_photo(2), "a cat");
      stale.complete((lines: [_line("private")], skipped: false));
      await Future<void>.delayed(Duration.zero);
      await selection.enter();
      expect(selection.matches, {0, 1});
      selection.select({1, 0});
      await selection.copy();
      expect(copy, "猫咪 A\ncat");
      await index.disable(clear: true);
      expect(selection.lines, isEmpty);
      expect(selection.active, isFalse);
      selection.dispose();
      await index.close();
      index.dispose();
      activity.dispose();
    },
  );
}

LibraryPhotoLine _line(String text) =>
    LibraryPhotoLine(text: text, left: 0, top: 0, right: 1, bottom: 1);
LibraryAsset _photo(int generation) => LibraryAsset(
  assetId: "a",
  locationId: "l",
  rootId: "r",
  activeScanId: "s",
  sourcePath: "img.png",
  displayPath: "img.png",
  relativePath: "img.png",
  previewPath: "thumb",
  fileSize: BigInt.one,
  modifiedUnixMs: 1,
  sourceRevision: null,
  sourceGeneration: BigInt.from(generation),
  width: 10,
  height: 10,
);

class _Service implements LibraryPhotoIndexService {
  bool installed = false;
  bool missing = false;
  final downloads = <bool>[];
  bool cleared = false;
  final starts = <bool>[];
  late _Job job;
  Future<LibraryPhotoText?> next = Future.value(null);
  @override
  Future<LibraryIndexConfiguration> configuration(
    LibraryPhotoIndex kind,
  ) async => (enabled: installed, bundled: false);
  @override
  Future<void> disable(LibraryPhotoIndex kind, {required bool clear}) async {
    if (starts.isNotEmpty) expect(job.retired.isCompleted, isTrue);
    cleared = clear;
    installed = false;
  }

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async =>
      const LibraryIndexProgress(LibraryIndexStage.off);
  @override
  Future<bool> needsDownload(LibraryPhotoIndex kind) async => missing;
  @override
  Future<LibraryIndexJob> start(
    LibraryPhotoIndex kind, {
    required bool enable,
    bool download = false,
    required bool retry,
  }) async {
    downloads.add(download);
    starts.add(enable);
    return job = _Job();
  }

  @override
  Future<LibraryPhotoText?> text(String location, BigInt generation) => next;
}

class _Job implements LibraryIndexJob {
  final retired = Completer<void>();
  String? urgent;
  bool failPriority = false;
  bool working = true;
  @override
  Future<void> prioritize(String location) async {
    if (failPriority) throw StateError('lost process');
    urgent = location;
  }

  @override
  Future<void> close() => retired.future;
  @override
  Future<LibraryIndexProgress> progress({required bool foregroundBusy}) async =>
      LibraryIndexProgress(
        working ? LibraryIndexStage.reading : LibraryIndexStage.finished,
        cursor: 14,
      );
}
