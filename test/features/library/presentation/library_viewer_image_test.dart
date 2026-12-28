import "dart:async";
import "dart:io";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:cedarflake_ame/features/library/adapters/platform/library_preview_image.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_source_read_scheduler.dart";
import "package:cedarflake_ame/features/library/application/ports/library_source_reader.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/presentation/library_preview_images.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_viewer_source_state.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_source_image.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_image_reveal.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_fade.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_image.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_filmstrip.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_launch.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_transition.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_source_notice.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/localized_test_app.dart";

void main() {
  testWidgets(
    "first filmstrip selections retain decoded pixels during preview upgrades",
    (tester) async {
      final bytes = await tester.runAsync(
        () async => [
          for (final color in [Colors.red, Colors.blue, Colors.green])
            await _png(color),
        ],
      );
      final images = {
        for (var index = 0; index < bytes!.length; index++) ...{
          "thumbnail-$index": MemoryImage(bytes[index]),
          "larger-$index": MemoryImage(Uint8List.fromList(bytes[index])),
        },
      };
      final selected = ValueNotifier<LibraryAsset?>(null);
      final scheduler = LibrarySourceReadScheduler(
        reader: const _SourceReader(),
      );
      final sources = {
        for (var index = 0; index < bytes.length; index++)
          "source-$index": Completer<ui.ImmutableBuffer>(),
      };
      final reads = <String>[];
      final origins = LibraryViewerOrigins();
      final assets = [
        for (var index = 0; index < bytes.length; index++)
          _asset("source-$index", id: "$index").withPreview(
            previewPath: "thumbnail-$index",
            width: 2,
            height: 2,
            previewStatus: LibraryPreviewStatus.ready,
          ),
      ];
      addTearDown(selected.dispose);
      addTearDown(scheduler.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(
              LibraryState(assets: assets),
            ),
            libraryPreviewImagesProvider.overrideWithValue(
              (path) => images[path]!,
            ),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryViewerOriginScope(
                origins: origins,
                prepare: (_) =>
                    fail("Navigation changed the gallery return target"),
                take: () => null,
                child: ValueListenableBuilder(
                  valueListenable: selected,
                  builder: (context, current, _) => Column(
                    children: [
                      Expanded(
                        child: current == null
                            ? const SizedBox.expand()
                            : LibraryViewerImage(
                                asset: current,
                                previewImages: (path) => images[path]!,
                                sourceReadScheduler: scheduler,
                                sourceBufferLoader: (path) {
                                  reads.add(path);
                                  return sources[path]!.future;
                                },
                              ),
                      ),
                      SizedBox(
                        height: 104,
                        child: LibraryViewerFilmstrip(
                          selection: current ?? assets.first,
                          onSelected: (asset) =>
                              selected.value = asset.withPreview(
                                previewPath: "larger-${assets.indexOf(asset)}",
                                width: 2,
                                height: 2,
                                previewStatus: LibraryPreviewStatus.ready,
                              ),
                          loadPrevious: () async {},
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _waitForFrame(
        tester,
        () =>
            tester
                .widgetList<RawImage>(find.byType(RawImage))
                .where((raw) => raw.image != null)
                .length ==
            assets.length,
      );
      for (var index = 0; index < assets.length; index++) {
        final asset = assets[index];
        final thumbnail = find.byKey(ValueKey(asset.galleryEntryId));
        final thumbnailPixels = tester
            .widget<RawImage>(
              find.descendant(of: thumbnail, matching: find.byType(RawImage)),
            )
            .image!;
        expect(origins.find(asset.galleryEntryId), isNull);
        expect(
          origins.findPreview(
            asset.galleryEntryId,
            images["thumbnail-$index"]!,
            asset: _asset("source-$index", id: "$index", generation: 2),
          ),
          isNull,
          reason: "A replacement source must not reuse the prior thumbnail",
        );
        await tester.tap(thumbnail);
        await tester.pump();
        final viewerPixels = tester.widgetList<RawImage>(
          find.descendant(
            of: find.byType(LibraryViewerImage),
            matching: find.byType(RawImage),
          ),
        );
        expect(
          viewerPixels.any(
            (raw) => raw.image?.isCloneOf(thumbnailPixels) ?? false,
          ),
          isTrue,
          reason:
              "First selection $index must display its thumbnail before the original is decoded",
        );
        sources[asset.sourcePath]!.complete(
          await tester.runAsync(
            () => ui.ImmutableBuffer.fromUint8List(bytes[index]),
          ),
        );
        await _waitForFrame(
          tester,
          () =>
              find.byKey(const Key("viewer-image-loading")).evaluate().isEmpty,
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(reads, [
          for (var item = 0; item <= index; item++) "source-$item",
        ]);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      for (var index = 0; index < assets.length; index++) {
        expect(
          origins.findPreview(
            assets[index].galleryEntryId,
            images["thumbnail-$index"]!,
          ),
          isNull,
        );
      }
      for (final image in images.values) {
        await image.evict();
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final route in [false, true]) {
    testWidgets(
      "${route ? 'review route' : 'gallery'} starts with the card's decoded thumbnail",
      (tester) async {
        final bytes = await tester.runAsync(() => _png(Colors.red));
        final thumbnail = ResizeImage(MemoryImage(bytes!), width: 1);
        final scheduler = LibrarySourceReadScheduler(
          reader: const _SourceReader(),
        );
        addTearDown(scheduler.dispose);
        final asset = _asset("pending-source.png").withPreview(
          previewPath: "uncached-preview.png",
          width: 2,
          height: 2,
          previewStatus: LibraryPreviewStatus.ready,
        );
        var open = false;
        Widget viewer() => LibraryViewerImage(
          asset: asset,
          previewImages: (_) => throw StateError("The card already has pixels"),
          sourceReadScheduler: scheduler,
          sourceBufferLoader: (_) => ui.ImmutableBuffer.fromUint8List(bytes),
        );
        await tester.pumpWidget(
          LocalizedTestApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, update) => LibraryViewerTransition(
                  viewer: open ? viewer() : null,
                  gallery: Builder(
                    builder: (context) => Center(
                      child: LibraryViewerLaunch(
                        locationId: asset.locationId,
                        onOpen: () {
                          if (route) {
                            unawaited(
                              Navigator.of(context).push<void>(
                                LibraryViewerRoute(
                                  context: context,
                                  origin: LibraryViewerOriginScope.of(
                                    context,
                                  )?.take(),
                                  builder: (_) => viewer(),
                                ),
                              ),
                            );
                          } else {
                            update(() => open = true);
                          }
                        },
                        builder: (context, imageKey, onOpen) => GestureDetector(
                          onTap: onOpen,
                          child: SizedBox.square(
                            dimension: 100,
                            child: LibraryImageReveal(
                              key: imageKey,
                              image: thumbnail,
                              revealIdentity: asset.locationId,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await _waitForFrame(
          tester,
          () => tester.widget<RawImage>(find.byType(RawImage)).image != null,
        );
        final pixels = tester.widget<RawImage>(find.byType(RawImage)).image!;
        await tester.tap(find.byType(LibraryViewerLaunch));
        await tester.pump();
        await tester.pump();
        final preview = find.descendant(
          of: find.byType(LibraryViewerImage),
          matching: find.byWidgetPredicate(
            (widget) => widget is Image && widget.image == thumbnail,
          ),
        );
        final visible = tester.widget<RawImage>(
          find.descendant(of: preview, matching: find.byType(RawImage)),
        );
        expect(visible.image!.isCloneOf(pixels), isTrue);
        expect(visible.filterQuality, FilterQuality.low);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await thumbnail.evict();
      },
    );
  }

  testWidgets(
    "source notices take the shared top slot before organization feedback",
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        "ame-viewer-priority-",
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final source = File(
        "${directory.path}${Platform.pathSeparator}source.png",
      );
      final bytes = await tester.runAsync(() => _png(Colors.blue));
      source.writeAsBytesSync(bytes!);
      await tester.pumpWidget(
        _viewer(_asset(source.path), operationNotice: const Text("已收藏")),
      );
      await _waitForFrame(tester, () => find.text("已收藏").evaluate().isNotEmpty);
      await tester.pumpWidget(
        _viewer(
          _asset(source.path),
          operationNotice: const Text("已收藏"),
          notice: LibraryViewerSourceNoticeBanner(
            notice: LibraryViewerSourceNotice.changed,
            onBack: () {},
          ),
        ),
      );
      expect(find.text("已收藏"), findsNothing);
      expect(find.text(testChinese.viewerSourceChanged), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    "source cache identity follows revision and generation, not preview",
    () {
      final original = _asset("same.png");
      final key = LibrarySourceImage(original, scheduler: _sourceScheduler);
      expect(
        LibrarySourceImage(_asset("same.png"), scheduler: _sourceScheduler),
        key,
      );
      expect(
        LibrarySourceImage(
          original.withPreview(
            previewPath: "new-preview.webp",
            width: 2,
            height: 2,
            previewStatus: LibraryPreviewStatus.ready,
          ),
          scheduler: _sourceScheduler,
        ),
        key,
      );
      expect(
        LibrarySourceImage(
          _asset("same.png", generation: 2),
          scheduler: _sourceScheduler,
        ),
        isNot(key),
      );
      expect(
        LibrarySourceImage(
          _asset("same.png", scanId: "scan-2"),
          scheduler: _sourceScheduler,
        ),
        isNot(key),
      );
      expect(
        LibrarySourceImage(
          _asset("same.png", revision: "revision-2"),
          scheduler: _sourceScheduler,
        ),
        isNot(key),
      );
      expect(
        LibrarySourceImage(_asset("renamed.png"), scheduler: _sourceScheduler),
        isNot(key),
      );
      expect(
        LibrarySourceImage(
          original,
          retryGeneration: 1,
          scheduler: _sourceScheduler,
        ),
        isNot(key),
      );
    },
  );

  testWidgets(
    "same path and size with restored time displays the new source generation",
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        "ame-viewer-source-",
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final file = File("${directory.path}${Platform.pathSeparator}source.png");
      final red = await tester.runAsync(() => _png(Colors.red));
      final blue = await tester.runAsync(() => _png(Colors.blue));
      file.writeAsBytesSync(red!);
      final timestamp = file.lastModifiedSync();
      await tester.pumpWidget(_viewer(_asset(file.path)));
      final before = tester.widget<Image>(find.byType(Image)).image;
      await _waitForFrame(
        tester,
        () => find.byType(RawImage).evaluate().isNotEmpty,
      );
      expect(await _visiblePixel(tester), [244, 67, 54, 255]);

      file.writeAsBytesSync(blue!);
      file.setLastModifiedSync(timestamp);
      expect(file.lengthSync(), red.length);
      expect(file.lastModifiedSync(), timestamp);
      await tester.pumpWidget(_viewer(_asset(file.path, generation: 2)));
      final after = tester.widget<Image>(find.byType(Image)).image;
      expect(after, isNot(before));
      await _waitForFrame(
        tester,
        () => find.byType(RawImage).evaluate().isNotEmpty,
      );
      expect(await _visiblePixel(tester), [33, 150, 243, 255]);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("retry resolves a fresh source stream for the same lease", (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync("ame-viewer-retry-");
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File("${directory.path}${Platform.pathSeparator}source.png");
    file.writeAsBytesSync(const []);
    await tester.pumpWidget(_viewer(_asset(file.path)));
    final before = tester.widget<Image>(find.byType(Image)).image;
    await _waitForFrame(
      tester,
      () => find.text("无法打开原图").evaluate().isNotEmpty,
    );
    expect(find.text("无法打开原图"), findsOneWidget);

    final bytes = await tester.runAsync(() => _png(Colors.blue));
    file.writeAsBytesSync(bytes!);
    await tester.tap(find.byKey(const Key("viewer-original-retry")));
    await tester.pump();
    final after = tester.widget<Image>(find.byType(Image)).image;
    expect(after, isNot(before));
    await _waitForFrame(
      tester,
      () => find.byType(RawImage).evaluate().isNotEmpty,
    );
    expect(await _visiblePixel(tester), [33, 150, 243, 255]);
    await tester.pump();
    expect(find.text("无法打开原图"), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    "source upgrade waits for flight and retains its visible preview",
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        "ame-viewer-handoff-",
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final preview = File(
        "${directory.path}${Platform.pathSeparator}preview.png",
      );
      final red = await tester.runAsync(() => _png(Colors.red));
      preview.writeAsBytesSync(red!);
      final source = Completer<ui.ImmutableBuffer>();
      final flight = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 20),
      )..forward();
      addTearDown(flight.dispose);
      final asset = _asset("pending-source.png").withPreview(
        previewPath: preview.path,
        width: 2,
        height: 2,
        previewStatus: LibraryPreviewStatus.ready,
      );
      await tester.pumpWidget(
        _viewer(asset, bufferLoader: (_) => source.future, flight: flight),
      );
      final previewFinder = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image == FileImage(preview),
      );
      await _waitForFrame(tester, () {
        final images = tester.widgetList<RawImage>(
          find.descendant(of: previewFinder, matching: find.byType(RawImage)),
        );
        return images.length == 1 && images.single.image != null;
      });
      final previewElement = tester.element(previewFinder);
      await FileImage(preview).evict();
      final blue = await tester.runAsync(() => _png(Colors.blue));
      final buffer = await tester.runAsync(
        () => ui.ImmutableBuffer.fromUint8List(blue!),
      );
      source.complete(buffer!);
      await _waitForFrame(
        tester,
        () => find.byKey(const Key("viewer-image-loading")).evaluate().isEmpty,
      );
      expect(tester.element(previewFinder), same(previewElement));
      expect(
        tester
            .widget<RawImage>(
              find.descendant(
                of: previewFinder,
                matching: find.byType(RawImage),
              ),
            )
            .image,
        isNotNull,
      );
      final sourceImage = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is LibrarySourceImage,
      );
      double opacity() => tester.widget<Image>(sourceImage).opacity!.value;
      expect(opacity(), 0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(), 0);
      expect(tester.element(previewFinder), same(previewElement));
      flight.value = 1;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      final blending = opacity();
      expect(blending, inExclusiveRange(0, 1));
      flight.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(opacity(), blending);
      expect(tester.element(previewFinder), same(previewElement));
      flight.value = 1;
      await tester.pump();
      expect(await _visiblePixel(tester), [33, 150, 243, 255]);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "confirmed removal replaces fallback retry without moving the image",
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        "ame-viewer-notice-",
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final preview = File(
        "${directory.path}${Platform.pathSeparator}preview.png",
      );
      final bytes = await tester.runAsync(() => _png(Colors.blue));
      preview.writeAsBytesSync(bytes!);
      final asset =
          _asset(
            "${directory.path}${Platform.pathSeparator}missing.png",
          ).withPreview(
            previewPath: preview.path,
            width: 2,
            height: 2,
            previewStatus: LibraryPreviewStatus.ready,
          );
      await tester.pumpWidget(_viewer(asset));
      await _waitForFrame(
        tester,
        () => find
            .text(testChinese.originalImagePreviewFallback)
            .evaluate()
            .isNotEmpty,
      );
      final imageRect = tester.getRect(find.byType(RawImage));
      var returned = false;
      await tester.pumpWidget(
        _viewer(
          asset,
          notice: LibraryViewerSourceNoticeBanner(
            notice: LibraryViewerSourceNotice.missing,
            onBack: () => returned = true,
          ),
        ),
      );
      expect(find.text(testChinese.viewerSourceMissing), findsOneWidget);
      expect(find.byKey(const Key("viewer-original-retry")), findsNothing);
      expect(find.text(testChinese.originalImagePreviewFallback), findsNothing);
      expect(tester.getRect(find.byType(RawImage)), imageRect);
      expect(await _visiblePixel(tester), [33, 150, 243, 255]);
      await tester.tap(find.byKey(const Key("viewer-source-action")));
      expect(returned, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  for (final corruptPreview in [false, true]) {
    testWidgets(
      "unreadable fallback does not claim to display a preview: corrupt $corruptPreview",
      (tester) async {
        final directory = Directory.systemTemp.createTempSync(
          "ame-viewer-unavailable-preview-",
        );
        addTearDown(() => directory.deleteSync(recursive: true));
        final source = File(
          "${directory.path}${Platform.pathSeparator}source.png",
        )..writeAsBytesSync(const []);
        final preview = File(
          "${directory.path}${Platform.pathSeparator}preview.png",
        );
        if (corruptPreview) {
          preview.writeAsBytesSync(const [0xFF, 0xD8, 0xFF]);
        }
        final asset = _asset(source.path).withPreview(
          previewPath: preview.path,
          width: 2,
          height: 2,
          previewStatus: LibraryPreviewStatus.ready,
        );
        await tester.pumpWidget(_viewer(asset));
        await _waitForFrame(
          tester,
          () => find.text("无法打开原图").evaluate().isNotEmpty,
        );
        expect(
          find.text(testChinese.originalImagePreviewFallback),
          findsNothing,
        );
        expect(find.text("重新打开"), findsOneWidget);

        await tester.pumpWidget(
          _viewer(
            asset,
            notice: LibraryViewerSourceNoticeBanner(
              notice: LibraryViewerSourceNotice.changed,
              onBack: () {},
              onReload: () {},
            ),
          ),
        );
        expect(find.byKey(const Key("viewer-source-action")), findsOneWidget);
        expect(find.byKey(const Key("viewer-original-retry")), findsNothing);
        expect(find.text(testChinese.originalImageUnavailable), findsNothing);
        await tester.pumpWidget(_viewer(asset));

        final bytes = await tester.runAsync(() => _png(Colors.blue));
        source.writeAsBytesSync(bytes!);
        await tester.tap(find.byKey(const Key("viewer-original-retry")));
        await tester.pump();
        await _waitForFrame(
          tester,
          () =>
              find
                  .byKey(const Key("viewer-image-loading"))
                  .evaluate()
                  .isEmpty &&
              find.byType(RawImage).evaluate().isNotEmpty,
        );
        expect(await _visiblePixel(tester), [33, 150, 243, 255]);
        expect(find.text("无法打开原图"), findsNothing);
        expect(find.byKey(const Key("viewer-original-retry")), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      },
    );
  }
}

final _sourceScheduler = LibrarySourceReadScheduler(
  reader: const _SourceReader(),
);

Widget _viewer(
  LibraryAsset asset, {
  LibrarySourceBufferLoader? bufferLoader,
  Widget? notice,
  Widget? operationNotice,
  Animation<double> flight = const AlwaysStoppedAnimation(1),
}) => LocalizedTestApp(
  home: Scaffold(
    body: LibraryViewerFlightScope(
      origin: null,
      animation: flight,
      child: LibraryViewerImage(
        previewImages: createLibraryPreviewImage,
        asset: asset,
        sourceReadScheduler: _sourceScheduler,
        sourceBufferLoader: bufferLoader,
        notice: notice,
        operationNotice: operationNotice,
      ),
    ),
  ),
);

class _SourceReader implements LibrarySourceReader {
  const _SourceReader();

  @override
  Future<LibrarySourceReadLease> acquire(LibraryAsset asset) async =>
      _SourceLease(asset.sourcePath);
}

class _SourceLease implements LibrarySourceReadLease {
  _SourceLease(this.sourcePath);

  @override
  final String sourcePath;

  @override
  Future<void> close() async {}
}

Future<Uint8List> _png(Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(
    recorder,
  ).drawRect(const Rect.fromLTWH(0, 0, 2, 2), Paint()..color = color);
  final picture = recorder.endRecording();
  final image = await picture.toImage(2, 2);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  final encoded = data!.buffer.asUint8List();
  return Uint8List(256)..setRange(0, encoded.length, encoded);
}

Future<void> _waitForFrame(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 250; attempt += 1) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (ready()) {
      return;
    }
  }
  fail(
    "The viewer did not publish its source image or failure within the frame budget",
  );
}

Future<List<int>> _visiblePixel(WidgetTester tester) async {
  await _waitForFrame(tester, () {
    final images = tester.widgetList<RawImage>(find.byType(RawImage)).toList();
    return images.length == 1 &&
        images.single.image != null &&
        (images.single.opacity?.value ?? 1) == 1;
  });
  final image = tester.widget<RawImage>(find.byType(RawImage)).image;
  if (image == null) {
    throw StateError("The viewer has no decoded source image");
  }
  final data = await tester.runAsync(image.toByteData);
  return data!.buffer.asUint8List().take(4).toList();
}

LibraryAsset _asset(
  String path, {
  String id = "1",
  int generation = 1,
  String revision = "r1",
  String scanId = "scan-1",
}) => LibraryAsset(
  assetId: "asset-$id",
  locationId: "location-$id",
  rootId: "root-1",
  activeScanId: scanId,
  sourcePath: path,
  displayPath: path,
  relativePath: "source.png",
  previewPath: "",
  fileSize: BigInt.from(256),
  modifiedUnixMs: 1234,
  sourceRevision: LibrarySourceRevisionEvidence(
    scheme: "test",
    value: revision,
  ),
  sourceGeneration: BigInt.from(generation),
  width: 2,
  height: 2,
  previewStatus: LibraryPreviewStatus.pending,
);
