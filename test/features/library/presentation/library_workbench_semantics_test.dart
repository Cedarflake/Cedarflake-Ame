import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_gallery_duplicates.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/domain/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_photo_tile.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_workbench.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/vertical_material_timeline_slider.dart";
import "package:cedarflake_ame/features/settings/presentation/pages/ame_settings_page.dart";
import "package:flutter/gestures.dart";
import "package:flutter/semantics.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/localized_test_app.dart";
import "../../../support/semantics/retained_semantics_update_harness.dart";
import "../support/library_organization_fixture.dart";
import "../support/library_review_fixture.dart";
import "support/library_screen_fixture.dart";

void main() {
  RetainedSemanticsUpdateBinding();
  setUp(RetainedSemanticsUpdateValidator.instance.reset);

  testWidgets(
    "rapid workspace reversals retire old controls and restore gallery actions",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      try {
        final catalog = await _openWorkbench(tester);

        Set<int> traversal() => tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.id)
            .toSet();

        int accessibleAction(String key) {
          final node = tester.getSemantics(find.byKey(Key(key)));
          expect(traversal(), contains(node.id), reason: key);
          expect(node.flagsCollection.isHidden, isFalse, reason: key);
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
            reason: key,
          );
          return node.id;
        }

        void checkReachablePhoto(String trace) {
          final visible = find.byType(LibraryPhotoTile).hitTestable();
          if (visible.evaluate().isEmpty) return;
          final photo = tester.widget<LibraryPhotoTile>(visible.first).asset;
          expect(
            tester.semantics.simulatedAccessibilityTraversal().any(
              (node) =>
                  node.label.contains(photo.relativePath) &&
                  node.getSemanticsData().hasAction(SemanticsAction.tap),
            ),
            isTrue,
            reason: "A clickable photo must also be accessible during $trace",
          );
        }

        Future<void> checkFrames(
          String key, {
          Set<int> retired = const <int>{},
          bool interrupt = false,
        }) async {
          for (var frame = 0; frame < 120; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            final trace = "$key frame $frame";
            RetainedSemanticsUpdateValidator.instance.verifyLatestUpdate(
              trace: trace,
            );
            if (key == "workbench-gallery" || key == "gallery-after-hover") {
              checkReachablePhoto(trace);
            }
            const choice = "library-review-queue-deferred";
            if (key == "library-review-queues" &&
                find
                    .byKey(const Key(choice))
                    .hitTestable()
                    .evaluate()
                    .isNotEmpty) {
              accessibleAction(choice);
            }
            if (retired.isNotEmpty) {
              expect(traversal().intersection(retired), isEmpty, reason: trace);
            }
            if (frame >= 2 &&
                (interrupt || !tester.binding.hasScheduledFrame)) {
              return;
            }
          }
          fail("$key did not settle");
        }

        Future<void> switchTo(
          String key,
          Set<int> retired, {
          bool interrupt = false,
        }) async {
          await tester.tap(find.byKey(Key(key)));
          await checkFrames(key, retired: retired, interrupt: interrupt);
        }

        Future<int> activate(String key) async {
          final id = accessibleAction(key);
          tester.semantics.tap(
            find.semantics.byPredicate((node) => node.id == id),
          );
          await checkFrames(key);
          return id;
        }

        expect(find.byType(LibraryPhotoTile).hitTestable(), findsOneWidget);
        checkReachablePhoto("initial gallery");
        final gallery = accessibleAction("library-select-button");
        await switchTo("workbench-albums", {gallery}, interrupt: true);
        final albums = accessibleAction("library-sidebar-favorites");
        await switchTo("workbench-duplicates", {
          gallery,
          albums,
        }, interrupt: true);
        final organize = accessibleAction("organize-review");
        await switchTo("workbench-albums", {
          gallery,
          organize,
        }, interrupt: true);
        final returnedAlbums = accessibleAction("library-sidebar-favorites");
        await switchTo("workbench-duplicates", {
          gallery,
          albums,
          returnedAlbums,
        });

        await activate("organize-review");
        final anchor = await activate("library-review-queues");
        final choice = await activate("library-review-queue-deferred");
        expect(
          catalog.loadQueries.last.organizationQueue,
          LibraryOrganizationQueue.deferred,
        );
        expect(traversal(), isNot(contains(choice)));
        final restored = accessibleAction("library-review-queues");

        await switchTo("workbench-albums", {
          choice,
          anchor,
          restored,
        }, interrupt: true);
        final lastAlbums = accessibleAction("library-sidebar-favorites");
        await switchTo("workbench-gallery", {
          lastAlbums,
          choice,
          anchor,
          restored,
        });
        await switchTo("workbench-albums", {choice, anchor, restored});
        final hoveredAlbums = accessibleAction("library-sidebar-favorites");
        const toggle = "library-sidebar-album-expand";
        final toggleId = accessibleAction(toggle);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        final hint = testChinese.collapseSection(testChinese.albums);
        await mouse.addPointer();
        try {
          await mouse.moveTo(tester.getCenter(find.byKey(const Key(toggle))));
          await tester.pump(const Duration(milliseconds: 600));
          await checkFrames("album-tooltip");
          expect(find.text(hint), findsOneWidget);
          final galleryId = accessibleAction("workbench-gallery");
          tester.semantics.tap(
            find.semantics.byPredicate((node) => node.id == galleryId),
          );
          await checkFrames(
            "gallery-after-hover",
            retired: {hoveredAlbums, toggleId, choice, anchor, restored},
          );
          expect(find.text(hint), findsNothing);
        } finally {
          await mouse.removePointer();
        }
        await activate("library-select-button");
        accessibleAction("library-cancel-selection");
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets("retained Settings restores semantics after closing its menu", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides(),
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryWorkbench(
                globalBarBuilder: (_) => const SizedBox(height: 64),
                albumsNavigationBuilder: (_) => const Text("Album list"),
                navigationBuilder: (width) =>
                    SizedBox(width: width, child: const Text("Folders")),
                galleryBuilder: (_) => Column(
                  children: [
                    const Text("Gallery"),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          width: 48,
                          child: VerticalMaterialTimelineSlider(
                            value: 0.35,
                            endpointInset: 24,
                            onChanged: (_) {},
                            onChangeStart: (_) {},
                            onChangeEnd: (_) {},
                            semanticLabelFor: (_) => "2026年3月",
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                duplicatesBuilder: (_) => const Text("Duplicates"),
                settingsBuilder: (_) =>
                    const AmeSettingsPage(hasLibraryRoots: false),
                onSidebarResizeChanged: (_) {},
                onPreferenceError: (_, error) => fail("$error"),
              ),
            ),
          ),
        ),
      );
      final timelineState = tester.state(
        find.byType(VerticalMaterialTimelineSlider),
      );
      for (var cycle = 0; cycle < 3; cycle += 1) {
        final settings = find.byKey(const Key("library-sidebar-settings"));
        await mouse.moveTo(tester.getCenter(settings));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(find.byType(Slider, skipOffstage: false), findsNothing);
        final themeChoice = find.byKey(const Key("ame-theme-choice"));
        await mouse.moveTo(tester.getCenter(themeChoice));
        await tester.tap(themeChoice);
        await tester.pumpAndSettle();
        RetainedSemanticsUpdateValidator.instance.verifyLatestUpdate(
          trace: "settings-open-$cycle",
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        RetainedSemanticsUpdateValidator.instance.verifyLatestUpdate(
          trace: "settings-closed-$cycle",
        );
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map(
            (node) => node.getSemanticsData().label,
          ),
          contains("设置"),
        );
        await tester.tap(find.byKey(const Key("workbench-gallery")));
        await tester.pumpAndSettle();
        expect(
          tester.state(find.byType(VerticalMaterialTimelineSlider)),
          same(timelineState),
        );
        expect(tester.widget<Slider>(find.byType(Slider)).value, 0.65);
      }
    } finally {
      await mouse.removePointer();
      semantics.dispose();
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    "gallery badges retain valid semantics when publication changes membership",
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final folded = ValueNotifier(false);
        addTearDown(folded.dispose);
        var groups = <String, LibraryDuplicateGroup>{};
        final container = ProviderContainer(
          overrides: applicationTestOverrides([
            libraryGalleryDuplicateAnnotationsProvider.overrideWith(
              (ref) async => groups,
            ),
          ]),
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: LocalizedTestApp(
              home: Scaffold(
                body: ValueListenableBuilder(
                  valueListenable: folded,
                  builder: (_, merged, _) => ListView(
                    children: [
                      Text(merged ? "1 张图片" : "2 张图片"),
                      Row(children: [_photo(0), if (!merged) _photo(1)]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        for (var cycle = 0; cycle < 3; cycle += 1) {
          groups = {
            for (var index = 0; index < 2; index += 1)
              "location-$index": const LibraryDuplicateGroup(
                digest:
                    "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
                byteLength: 20,
                locationCount: 2,
                physicalFileCount: 2,
                representativeLocationId: "location-0",
                representativePath: r"C:\fixture\0.jpg",
              ),
          };
          container.invalidate(libraryGalleryDuplicateAnnotationsProvider);
          folded.value = true;
          await tester.pump();
          await tester.pump();
          RetainedSemanticsUpdateValidator.instance.verifyLatestUpdate(
            trace: "badges-folded-$cycle",
          );
          groups = {};
          container.invalidate(libraryGalleryDuplicateAnnotationsProvider);
          folded.value = false;
          await tester.pump();
          await tester.pump();
          RetainedSemanticsUpdateValidator.instance.verifyLatestUpdate(
            trace: "badges-expanded-$cycle",
          );
        }
      } finally {
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}

Future<RecordingQueryCatalog> _openWorkbench(WidgetTester tester) async {
  final state = populatedScreenState(totalItems: 1);
  final catalog = RecordingQueryCatalog(
    LibrarySnapshot(
      catalogPath: state.catalogPath!,
      revision: state.catalogRevision!,
      queryId: state.queryId,
      roots: state.roots,
      assets: state.assets,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: applicationTestOverrides([
        initialLibraryStateProvider.overrideWithValue(state),
        libraryCatalogProvider.overrideWithValue(catalog),
        libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
        libraryOrganizationProvider.overrideWithValue(
          OrganizationServiceFixture(),
        ),
        libraryReviewProvider.overrideWithValue(ReviewServiceFixture()),
      ]),
      child: const AmeApp(),
    ),
  );
  await tester.pumpAndSettle();
  return catalog;
}

Widget _photo(int index) => LibraryPhotoTile(
  key: ValueKey(index),
  asset: LibraryAsset(
    assetId: "asset-$index",
    locationId: "location-$index",
    rootId: "root",
    activeScanId: "scan",
    sourceRevision: null,
    sourceGeneration: BigInt.from(index + 1),
    sourcePath: "C:\\fixture\\$index.jpg",
    displayPath: "C:\\fixture\\$index.jpg",
    relativePath: "$index.jpg",
    previewPath: "",
    fileSize: BigInt.from(20),
    modifiedUnixMs: 1,
    width: 4,
    height: 3,
    previewStatus: LibraryPreviewStatus.pending,
  ),
  width: 240,
  height: 180,
  isSelecting: false,
  isSelected: false,
  onOpen: (_) {},
  onToggleSelection: (_) {},
  onViewInformation: (_) {},
  onCopyPath: (_) {},
  onRevealFile: (_) {},
);
