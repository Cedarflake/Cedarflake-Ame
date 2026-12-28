import "dart:async";

import "package:cedarflake_ame/features/library/application/library_analysis_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_foreground_reads.dart";
import "package:cedarflake_ame/features/library/application/library_index_pages.dart";
import "package:cedarflake_ame/features/library/application/library_photo_index_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_photo_index_service.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_asset.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_photo_text_selection.dart";
import "package:cedarflake_ame/features/library/application/ports/viewer_text_reader.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_photo_text_layer.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_photo_text_geometry.dart";
import "package:flutter/gestures.dart" show PointerDeviceKind;
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "erasing an index discards an outstanding page and its navigation",
    () async {
      final activity = LibraryForegroundReads();
      final service = _Service();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.people,
        activity,
      );
      final first = Completer<void>();
      final delayed = Completer<int>();
      final pages = LibraryIndexPages<int>(
        index: index,
        waitForCursor: false,
        load: ({required cursor, required offset}) async =>
            offset == 0 ? 1 : delayed.future,
        onPage: (_, _, _) => first.complete(),
      );
      addTearDown(() async {
        pages.dispose();
        await index.close();
        index.dispose();
        activity.dispose();
      });
      await first.future;
      final pending = pages.next(32);
      await index.disable(clear: true);
      delayed.complete(2);
      await pending;
      expect(pages.page, isNull);
      expect(pages.reading, isFalse);
      expect(pages.hasPrevious, isFalse);
    },
  );
  test(
    "retry keeps the failed group offset and only commits successful moves",
    () async {
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        _Service(),
        LibraryPhotoIndex.people,
        activity,
      );
      final loaded = Completer<void>();
      var reject = true;
      final pages = LibraryIndexPages<int>(
        index: index,
        waitForCursor: false,
        load: ({required cursor, required offset}) async {
          if (offset == 32 && reject) throw StateError("unavailable");
          return offset;
        },
        onPage: (_, _, _) {
          if (!loaded.isCompleted) loaded.complete();
        },
      );
      addTearDown(() async {
        pages.dispose();
        await index.close();
        index.dispose();
        activity.dispose();
      });
      await loaded.future;
      await pages.next(32);
      expect(pages.failed, isTrue);
      expect(pages.page, 0);
      expect(pages.hasPrevious, isFalse);
      reject = false;
      await pages.retry();
      expect(pages.page, 32);
      expect(pages.failed, isFalse);
      expect(pages.hasPrevious, isTrue);
      await pages.previous();
      expect(pages.page, 0);
      expect(pages.hasPrevious, isFalse);
    },
  );

  for (final fails in [false, true]) {
    test(
      "manual paging supersedes a background index ${fails ? 'failure' : 'refresh'}",
      () async {
        final foreground = LibraryForegroundReads();
        final service = _Service()..cursor = 1;
        final index = LibraryPhotoIndexController(
          service,
          LibraryPhotoIndex.places,
          foreground,
        );
        final first = Completer<void>();
        final refreshing = Completer<int>();
        final requests = <(int, int)>[];
        final pages = LibraryIndexPages<int>(
          index: index,
          load: ({required cursor, required offset}) async {
            requests.add((cursor, offset));
            return cursor == 2 ? refreshing.future : offset;
          },
          onPage: (_, _, _) {
            if (!first.isCompleted) first.complete();
          },
        );
        addTearDown(() async {
          pages.dispose();
          await index.close();
          index.dispose();
          foreground.dispose();
        });

        await first.future;
        service.cursor = 2;
        await index.inspect();
        expect(requests, [(1, 0), (2, 0)]);
        expect(pages.reading, isFalse);
        expect(pages.page, 0);
        await pages.next(32);
        expect(requests.last, (1, 32));
        if (fails) {
          refreshing.completeError(StateError("superseded index"));
        } else {
          refreshing.complete(64);
        }
        await Future<void>.delayed(Duration.zero);
        expect(pages.page, 32);
        expect(pages.cursor, 1);
        expect(pages.hasPrevious, isTrue);
        expect(pages.failed, isFalse);
        expect(pages.reading, isFalse);
      },
    );
  }

  test(
    "rapid index inspections share a read until the catalog or settings change",
    () async {
      final foreground = LibraryForegroundReads();
      final service = _CountingService();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.places,
        foreground,
      );
      addTearDown(() async {
        await index.close();
        index.dispose();
        foreground.dispose();
      });

      final reading = index.inspect();
      await service.countStarted.future;
      final visits = List.generate(12, (_) => index.inspect());
      index.catalogChanged();
      final fresh = index.inspect();
      final clear = index.disable(clear: true);
      final afterClear = index.inspect();
      service.countGate.complete();
      await Future.wait([reading, ...visits, fresh, clear, afterClear]);
      expect(service.countsAfterClear, [false, false, true]);
      expect(index.status.cursor, 0);
      expect(index.erased, 1);
      await index.inspect();
      expect(service.countsAfterClear, hasLength(4));
    },
  );

  for (final kind in [LibraryPhotoIndex.people, LibraryPhotoIndex.text]) {
    test("clearing $kind supersedes a pending package check", () async {
      final foreground = LibraryForegroundReads();
      final pending = Completer<bool>();
      final service = _Service()..packageCheck = pending.future;
      final index = LibraryPhotoIndexController(service, kind, foreground);
      addTearDown(() async {
        await index.close();
        index.dispose();
        foreground.dispose();
      });
      await index.inspect();
      var prompts = 0;
      final enabling = index.requestEnable(showDownload: () => prompts++);
      await index.disable(clear: true);
      pending.complete(kind == LibraryPhotoIndex.text);
      await enabling;
      expect(service.cleared, isTrue);
      expect(service.starts, isEmpty);
      expect(prompts, 0);
      expect(index.automatic, isFalse);
      expect(index.status.stage, LibraryIndexStage.off);
    });
  }

  testWidgets(
    "a drag copies one character, reverse ranges and whole rows independently",
    (tester) async {
      final activity = LibraryForegroundReads();
      final service = _Service()
        ..next = Future.value((
          lines: [
            const LibraryPhotoLine(
              text: "猫青空",
              left: 0,
              right: 1,
              top: 0,
              bottom: 0.25,
              cuts: [14000, 45000],
            ),
            const LibraryPhotoLine(
              text: "A👩‍🔬é",
              left: 0,
              right: 1,
              top: 0.4,
              bottom: 0.65,
              cuts: [8000, 16000, 32000, 48000, 56000],
            ),
          ],
          skipped: false,
        ));
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.text,
        activity,
      );
      String? copy;
      final selection = LibraryPhotoTextSelection(
        index,
        (value) async => copy = value,
      )..update(_photo(1), "");
      await selection.enter();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 200,
              child: LibraryPhotoTextLayer(
                text: selection,
                imageSize: const Size(400, 200),
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(LibraryPhotoTextLayer));
      Future<void> drag(Offset from, Offset to) async {
        final gesture = await tester.startGesture(
          origin + from,
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveTo(origin + Offset.lerp(from, to, 0.6)!);
        await gesture.moveTo(origin + to);
        await gesture.up();
        await tester.pump();
        await selection.copy();
      }

      await drag(const Offset(92, 25), const Offset(113, 25));
      expect(copy, "青");
      await drag(const Offset(333, 25), const Offset(168, 25));
      expect(copy, "青空");
      await drag(const Offset(130, 116), const Offset(186, 116));
      expect(copy, "👩‍🔬");
      await drag(const Offset(344, 116), const Offset(399, 116));
      expect(copy, "é");
      await drag(const Offset(170, 25), const Offset(189, 115));
      expect(copy, "猫青空\nA👩‍🔬é");
      await tester.tapAt(origin + const Offset(30, 25));
      await tester.pump();
      await selection.copy();
      expect(copy, "A👩‍🔬é");
      await tester.pumpWidget(const SizedBox.shrink());
      selection.dispose();
      await index.close();
      index.dispose();
      activity.dispose();
    },
  );

  test(
    "close full-width boundaries include the last stroke, without flattening irregular gaps",
    () {
      LibraryTextGeometry geometry(List<int> cuts) => LibraryTextGeometry(
        LibraryPhotoLine(
          text: "图片搜索",
          left: 0,
          top: 0,
          right: 1,
          bottom: 1,
          cuts: cuts,
        ),
      );
      final regular = geometry([15066, 30131, 46767]);
      final selection = regular.range(0, .31, .48);
      expect((selection.start, selection.end), (1, 2));
      final spaced = geometry([8000, 30131, 46767]);
      expect(spaced.range(0, .31, .48).end, 3);
    },
  );

  testWidgets(
    "previously indexed lines remain selectable without splitting graphemes",
    (tester) async {
      final old = LibraryTextGeometry(_line("猫é👩‍🔬"));
      expect(old.offsets, [0, 1, 3, 8]);
      expect(old.range(0, 0, 0).end, 1);
      final last = old.range(0, 1, 1);
      expect(last.start, 3);
      expect(last.end, 8);
    },
  );

  test(
    "switching external images cancels the old read and never copies its text",
    () async {
      final reader = _ViewerReader();
      String? copied;
      final selection = LibraryPhotoTextSelection(
        null,
        (value) async => copied = value,
      );
      selection.update(_photo(1), null);
      final old = selection.enter(reader: reader);
      await Future<void>.delayed(Duration.zero);
      final previous = reader.request;
      selection.update(_photo(2), null);
      expect(previous.closed, isTrue);
      final current = selection.enter(reader: reader);
      reader.request.result.complete((lines: [_line("新照片")], skipped: false));
      await current;
      previous.result.complete((lines: [_line("old")], skipped: false));
      await old;
      await selection.copy();
      expect(copied, "新照片");
      selection.leave();
      expect(selection.lines, isEmpty);
      selection.dispose();
    },
  );

  testWidgets(
    "manual reading continues when the background queue is suspended",
    (tester) async {
      final service = _Service();
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.text,
        activity,
      );
      await index.enable();
      final reader = _ViewerReader();
      final photo = _photo(3);
      String? copied;
      final selection = LibraryPhotoTextSelection(
        index,
        (value) async => copied = value,
      )..update(photo, "");
      await selection.enter(reader: reader);
      expect(service.job.urgent, photo.locationId);
      index.setSuspended(true);
      service.job.retired.complete();
      await tester.pump();
      expect(index.status.stage, LibraryIndexStage.waiting);
      reader.request.result.complete((lines: [_line("April")], skipped: false));
      await tester.pump();
      await selection.copy();
      expect(copied, "April");
      expect(service.starts, [true]);
      selection.dispose();
      await index.close();
      index.dispose();
      activity.dispose();
    },
  );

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

  testWidgets(
    "indexing yields at the first lease and publishes only changed progress",
    (tester) async {
      final service = _Service();
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.quality,
        activity,
      );
      await index.enable();
      final job = service.job;
      try {
        final published = <LibraryIndexStage>[];
        index.addListener(() => published.add(index.status.stage));
        final preview = activity.acquire();
        await tester.pump();
        expect(job.demand, [false, true]);
        for (var i = 0; i < 20; i++) {
          activity.acquire().close();
        }
        preview.close();
        await tester.pump();
        expect(job.demand, [false, true]);
        await tester.pump(const Duration(milliseconds: 400));
        expect(job.demand.last, isFalse);
        expect(published, isEmpty);

        final pending = job.pending = Completer<void>();
        await tester.pump(const Duration(milliseconds: 400));
        final viewer = activity.acquire();
        await tester.pump();
        expect(job.demand.last, isFalse);
        job.cursor++;
        pending.complete();
        await tester.pump();
        expect(job.demand.last, isTrue);
        expect(index.status.cursor, job.cursor);
        viewer.close();
        job.working = false;
        job.retired.complete();
        await tester.pump(const Duration(milliseconds: 400));
        expect(published, [
          LibraryIndexStage.reading,
          LibraryIndexStage.finished,
        ]);
        expect(service.starts, [true]);
      } finally {
        if (!job.retired.isCompleted) job.retired.complete();
        await index.close();
        index.dispose();
        activity.dispose();
      }
    },
  );

  testWidgets(
    "busy catalog holds one pending pass and a newer revision survives retirement",
    (tester) async {
      final service = _Service()..installed = true;
      final activity = LibraryForegroundReads();
      final index = LibraryPhotoIndexController(
        service,
        LibraryPhotoIndex.places,
        activity,
      );
      try {
        LibraryAnalysisWork? previous;
        void publish(int revision, {bool busy = false}) {
          final next = (revision: BigInt.from(revision), isBusy: busy);
          index.acceptCatalog(previous, next);
          previous = next;
        }

        publish(1, busy: true);
        await index.restore();
        await tester.pump(const Duration(seconds: 1));
        expect(index.status.stage, LibraryIndexStage.waiting);
        var notifications = 0;
        index.addListener(() => notifications++);
        publish(2, busy: true);
        await tester.pump(const Duration(minutes: 1));
        expect(service.starts, isEmpty);
        expect(notifications, 0);
        publish(2);
        await tester.pump(const Duration(seconds: 1));
        expect(service.starts, [false]);
        service.job.working = false;
        await tester.pump(const Duration(milliseconds: 400));
        publish(3);
        publish(4);
        await tester.pump(const Duration(seconds: 3));
        expect(service.starts, [false]);
        service.job.retired.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        expect(service.starts, [false, false]);
        service.job.working = false;
        service.job.retired.complete();
        await tester.pump(const Duration(milliseconds: 400));
        publish(4, busy: true);
        publish(4);
        await tester.pump(const Duration(seconds: 3));
        expect(service.starts, [false, false]);
        expect(index.status.stage, LibraryIndexStage.finished);
      } finally {
        if (service.starts.isNotEmpty && !service.job.retired.isCompleted) {
          service.job.retired.complete();
        }
        await index.close();
        index.dispose();
        activity.dispose();
      }
    },
  );

  testWidgets("only pending work resumes after memory pressure or sleep", (
    tester,
  ) async {
    final service = _Service()..installed = true;
    final activity = LibraryForegroundReads();
    final index = LibraryPhotoIndexController(
      service,
      LibraryPhotoIndex.quality,
      activity,
    );
    await index.restore();
    await tester.pump(const Duration(seconds: 1));
    try {
      service.job.working = false;
      service.job.retired.complete();
      await tester.pump(const Duration(milliseconds: 500));
      expect(index.status.stage, LibraryIndexStage.finished);

      index.memoryPressure();
      await tester.pump();
      expect(index.status.stage, LibraryIndexStage.finished);
      await tester.pump(const Duration(seconds: 21));
      await tester.pump();
      expect(service.starts, [false]);

      index.setSuspended(true);
      await tester.pump();
      expect(index.status.stage, LibraryIndexStage.finished);
      index.catalogChanged();
      await tester.pump(const Duration(seconds: 3));
      expect(service.starts, [false]);
      index.setSuspended(false);
      await tester.pump(const Duration(seconds: 2));
      expect(service.starts, [false, false]);
      expect(index.status.stage, LibraryIndexStage.reading);
    } finally {
      if (!service.job.retired.isCompleted) service.job.retired.complete();
      await index.close();
      index.dispose();
      activity.dispose();
    }
  });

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
    index.setSuspended(true);
    await tester.pump();
    index.setSuspended(false);
    await tester.pump(const Duration(seconds: 2));
    expect(index.status.stage, LibraryIndexStage.failed);
    expect(service.starts, [true]);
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
  int cursor = 0;
  bool installed = false;
  bool missing = false;
  Future<bool>? packageCheck;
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
      LibraryIndexProgress(LibraryIndexStage.off, cursor: cursor);
  @override
  Future<bool> needsDownload(LibraryPhotoIndex kind) =>
      packageCheck ?? Future.value(missing);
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

class _CountingService extends _Service {
  final countStarted = Completer<void>();
  final countGate = Completer<void>();
  final countsAfterClear = <bool>[];

  @override
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind) async {
    countsAfterClear.add(cleared);
    if (!countStarted.isCompleted) countStarted.complete();
    await countGate.future;
    return LibraryIndexProgress(LibraryIndexStage.off, cursor: cleared ? 0 : 7);
  }
}

class _Job implements LibraryIndexJob {
  final retired = Completer<void>();
  final demand = <bool>[];
  int cursor = 14;
  Completer<void>? pending;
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
  Future<LibraryIndexProgress> progress({required bool foregroundBusy}) async {
    demand.add(foregroundBusy);
    await pending?.future;
    return LibraryIndexProgress(
      working ? LibraryIndexStage.reading : LibraryIndexStage.finished,
      cursor: cursor,
    );
  }
}

class _ViewerReader implements ViewerTextReader {
  late _Request request;

  @override
  Future<ViewerTextRequest> openText(LibraryAsset asset) async =>
      request = _Request();
}

class _Request implements ViewerTextRequest {
  bool closed = false;
  final result = Completer<LibraryPhotoText>();

  @override
  Future<LibraryPhotoText> recognize({required bool install}) => result.future;

  @override
  Future<ViewerTextTransfer?> progress() async => null;

  @override
  Future<void> close() async {
    closed = true;
  }
}
