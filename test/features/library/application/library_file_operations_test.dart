import "dart:async";

import "package:cedarflake_ame/features/library/application/directory_picker.dart";
import "package:cedarflake_ame/features/library/application/ports/directory_picker.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_menu.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_group_thumbnail.dart";
import "package:cedarflake_ame/app/presentation/ame_dialog.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_metadata_edit_draft.dart";
import "package:cedarflake_ame/app/presentation/ame_loading_indicator.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_duplicate_review_controller.dart";
import "package:cedarflake_ame/features/library/application/library_similar_review_controller.dart";
import "package:cedarflake_ame/features/library/application/library_file_selection.dart";
import "package:cedarflake_ame/features/library/application/library_file_templates.dart";
import "package:cedarflake_ame/features/library/application/library_file_publication.dart";
import "package:cedarflake_ame/features/library/application/library_file_selection_scope.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_exact_duplicates.dart";
import "package:cedarflake_ame/features/library/domain/library_gallery_group.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/domain/library_similar_review.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_action_dialog.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_delete_file_action.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_history.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_photo_context_menu.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_duplicate_workspace.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_cleanup_action.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_results.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_duplicate_locations_sheet.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_sidebar_selection_icon.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/gallery_group_fixtures.dart";
import "../../../support/localized_test_app.dart";
import "../../../support/similar_review_fixtures.dart";
import "../support/library_organization_fixture.dart";

void main() {
  testWidgets("shared delete action preserves admission and confirmation", (
    tester,
  ) async {
    final backend = _Backend();
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    final target = LibraryOrganizationTarget.fromAsset(reviewAsset("one"));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
        child: LocalizedTestApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: enabled,
              builder: (context, canDelete, child) => LibraryDeleteFileAction(
                target: target,
                enabled: canDelete,
                builder: (context, onDelete) => TextButton(
                  key: const Key("delete-current-file"),
                  onPressed: onDelete,
                  child: const Text("Delete current file"),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final entry = find.byKey(const Key("delete-current-file"));
    expect(tester.widget<TextButton>(entry).onPressed, isNull);
    enabled.value = true;
    await tester.pump();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(backend.appendedLocations.single, [target]);
    expect(backend.commands, isEmpty);
    expect(
      tester
          .widget<Checkbox>(
            find.byKey(const Key("library-file-permanent-delete")),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.text(testChinese.cancel));
    await tester.pumpAndSettle();
    expect(backend.commands, isEmpty);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, testChinese.deleteAction),
    );
    await tester.pumpAndSettle();
    expect(backend.commands.single.action, LibraryFileAction.recycle);
  });

  testWidgets("member tray separates group cleanup from selected files", (
    tester,
  ) async {
    for (final filter in [
      LibraryGalleryGroupFilter.exact,
      LibraryGalleryGroupFilter.similar,
    ]) {
      final backend = _Backend();
      final key = filter == LibraryGalleryGroupFilter.exact
          ? LibraryExactGalleryGroupKey(reviewGroup.digest, BigInt.from(1024))
          : const LibrarySimilarGalleryGroupKey("similar-group");
      final query = LibraryGalleryQuery(rootId: "root", groupFilter: filter);
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(filter),
          overrides: applicationTestOverrides([
            libraryControllerProvider.overrideWith(ReviewFixtureLibrary.new),
            libraryFileOperationsProvider.overrideWithValue(backend),
            libraryGroupMemberCatalogProvider.overrideWithValue(
              LocationPageGroupCatalog(
                (_) async => const LibraryDuplicateLocationPage(
                  locationCount: 2,
                  locations: [
                    LibraryDuplicateLocation(
                      locationId: "one",
                      displayPath: r"C:\fixture\one.png",
                      availability: LibraryDuplicateAvailability.local,
                    ),
                    LibraryDuplicateLocation(
                      locationId: "two",
                      displayPath: r"C:\fixture\two.png",
                      availability: LibraryDuplicateAvailability.local,
                    ),
                  ],
                ),
              ),
            ),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryDuplicateLocationsSheet(
                galleryGroup: LibraryGalleryGroup(key: key, memberCount: 2),
                query: query,
                currentLocationId: "one",
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          filter == LibraryGalleryGroupFilter.exact
              ? testChinese.deleteDuplicatePhotos
              : testChinese.deleteSimilarPhotos,
        ),
      );
      await tester.pumpAndSettle();
      final cleanup = backend.selections.single as LibraryCleanupInGallery;
      expect(cleanup.selection.query, query);
      expect(cleanup.selection.allMatching, isFalse);
      expect(backend.appendedIds, [
        [key.entryId],
      ]);
      expect(backend.commands, isEmpty);
      expect(
        tester
            .widget<Checkbox>(
              find.byKey(const Key("library-file-permanent-delete")),
            )
            .value,
        isFalse,
      );
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey("duplicate-location-two")),
          matching: find.byType(LibrarySidebarSelectionIcon),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.deleteSelected));
      await tester.pumpAndSettle();
      expect(backend.selections.last, isA<LibraryFilesAtLocations>());
      final targets = backend.appendedLocations.single;
      expect(targets.single.locationId, "two");
      expect(targets.single.sourceGeneration, BigInt.one);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    "album moves default to year folders and retain other structures",
    (tester) async {
      final backend = _Backend();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryFileOperationsProvider.overrideWithValue(backend),
            directoryPickerProvider.overrideWithValue(_ExportPicker()),
          ],
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryFileMenu(
                selection: LibraryOrganizationSelection(
                  query: const LibraryGalleryQuery(
                    collection: LibraryGalleryCollection.album("travel"),
                  ),
                  catalogRevision: BigInt.one,
                  allMatching: true,
                  assetIds: const [],
                ),
                enabled: true,
                onCommitted: () {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(testChinese.file));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.move));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.byAlbumYear), findsOneWidget);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.chooseFolder));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, testChinese.move));
      await tester.pumpAndSettle();
      expect(
        backend.commands.single.rule,
        LibraryFileOrganizationRule.albumYear,
      );
      expect(backend.commands.single.directory, r"C:\Destination");

      await tester.tap(find.text(testChinese.file));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.move));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.byAlbumYear));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.byDate));
      await tester.pumpAndSettle();
      expect(find.textContaining("YYYY-MM"), findsOneWidget);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      expect(backend.commands, hasLength(1));
      expect(
        initialFileOrganizationRule(
          action: LibraryFileAction.move,
          query: const LibraryGalleryQuery(),
        ),
        LibraryFileOrganizationRule.direct,
      );
    },
  );

  testWidgets(
    "metadata edits and privacy cleanup require separate consent to modify originals",
    (tester) async {
      final backend = _Backend()
        ..summary = const LibraryFileSelectionSummary(3, 900);
      final strings = await AppLocalizations.delegate.load(
        const Locale.fromSubtags(languageCode: "zh", scriptCode: "Hans"),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            libraryFileOperationsProvider.overrideWithValue(backend),
            directoryPickerProvider.overrideWithValue(_ExportPicker()),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryFileMenu(
                selection: LibraryOrganizationSelection(
                  query: const LibraryGalleryQuery(),
                  catalogRevision: BigInt.one,
                  allMatching: true,
                  assetIds: const [],
                ),
                enabled: true,
                onCommitted: () {},
              ),
            ),
          ),
        ),
      );
      Future<void> choose(String label) async {
        final target = find.text(label).last;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await choose(strings.file);
      await choose(strings.editPhotoMetadata);
      final update = find.byKey(const Key("library-file-update-original"));
      bool editsOriginal() => tester.widget<Checkbox>(update).value!;
      expect(editsOriginal(), isFalse);
      await choose(strings.chooseFolder);
      bool canSave() =>
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, strings.metadataSaveCopy),
              )
              .onPressed !=
          null;
      expect(canSave(), isFalse);
      await choose(strings.metadataKeepTime);
      await tester.tap(
        find.byKey(ValueKey("ame-choice-option-${CaptureChange.earlier}")),
      );
      await tester.pumpAndSettle();
      final hours = find.byKey(const ValueKey("metadata-hours"));
      await tester.enterText(hours, "24");
      await tester.pumpAndSettle();
      expect(canSave(), isFalse);
      await tester.enterText(hours, "1");
      await tester.pumpAndSettle();
      expect(canSave(), isTrue);
      await tester.enterText(
        find.byKey(const ValueKey("metadata-artist")),
        "Test artist",
      );
      await tester.pumpAndSettle();
      await choose(strings.metadataEditOriginal);
      expect(editsOriginal(), isTrue);
      expect(find.text(strings.destinationFolder), findsNothing);
      await choose(strings.metadataEditOriginal);
      expect(canSave(), isTrue);
      await choose(strings.metadataEditOriginal);
      await choose(strings.cancel);
      await choose(strings.file);
      await choose(strings.metadataPrivate);
      expect(editsOriginal(), isFalse);
      expect(canSave(), isFalse);
      await choose(strings.chooseFolder);
      expect(canSave(), isTrue);
      expect(backend.commands, isEmpty);
      await choose(strings.metadataSaveCopy);
      final command = backend.commands.single;
      expect(command.action, LibraryFileAction.removePrivateMetadata);
      expect(command.directory, r"C:\Destination");
      expect(command.rule, LibraryFileOrganizationRule.direct);
      expect(command.metadataEdit!.stripPrivate, isTrue);
      expect(command.metadataEdit!.artist, isNull);
      expect(command.metadataEdit!.shiftMinutes, isNull);
      expect(command.updateOriginal, isFalse);

      await choose(strings.file);
      await choose(strings.editPhotoMetadata);
      await choose(strings.chooseFolder);
      await choose(strings.metadataEditOriginal);
      final confirm = find.widgetWithText(
        FilledButton,
        strings.metadataUpdateOriginal,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey("metadata-artist")),
        "Ame",
      );
      await tester.pumpAndSettle();
      await choose(strings.metadataUpdateOriginal);
      final edit = backend.commands.last;
      expect(edit.updateOriginal, isTrue);
      expect(edit.directory, isNull);
      expect(edit.metadataEdit!.artist, "Ame");

      await choose(strings.file);
      await choose(strings.metadataPrivate);
      expect(editsOriginal(), isFalse);
      expect(canSave(), isFalse);
      await tester.ensureVisible(update);
      await tester.tap(update);
      await tester.pumpAndSettle();
      await choose(strings.metadataUpdateOriginal);
      expect(backend.commands, hasLength(3));
      expect(backend.commands.last.directory, isNull);
      expect(backend.commands.last.updateOriginal, isTrue);
      expect(backend.commands.last.metadataEdit!.stripPrivate, isTrue);
      expect(find.byType(AmeDialog), findsNothing);
    },
  );
  test("a clock change needs a real local date or a nonzero signed offset", () {
    final draft = LibraryMetadataEditDraft()..change = CaptureChange.set;
    draft.fields[MetadataInput.date] = "2023-02-29";
    draft.fields[MetadataInput.clock] = "23:59:59";
    expect(draft.edit, isNull);
    draft.fields[MetadataInput.date] = "2024-02-29";
    expect(draft.edit!.captureTime, "2024-02-29T23:59:59");
    draft.fields[MetadataInput.clock] = "24:00:00";
    expect(draft.edit, isNull);
    draft.change = CaptureChange.earlier;
    expect(draft.edit, isNull);
    draft.fields[MetadataInput.days] = "1";
    draft.fields[MetadataInput.minutes] = "30";
    expect(draft.edit!.shiftMinutes, -1470);
    draft.change = CaptureChange.later;
    expect(draft.edit!.shiftMinutes, 1470);
    expect(draft.edit!.captureTime, isNull);
    draft.fields[MetadataInput.artist] = "猫" * 43;
    expect(draft.edit, isNull);
  });
  testWidgets(
    "a large template window reuses the visible ordinals after field edits",
    (tester) async {
      const count = 70137;
      final backend = _Backend()
        ..summary = const LibraryFileSelectionSummary(count, 150000);
      final requested = <int>[];
      final pendingTail = Completer<void>();
      backend.page = (template, after, limit) async {
        requested.add(after);
        if (after > 0 && template.contains("[abc]")) await pendingTail.future;
        return List.generate(
          (count - after).clamp(0, limit),
          (i) => (
            sourcePath: "source.png",
            original: "img-${i + after}.png",
            destination: "$template-${i + after}.png",
          ),
        );
      };
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1190, 730);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryFileOperationsProvider.overrideWithValue(backend),
            libraryFileTemplateStoreProvider.overrideWithValue(
              MemoryPreferenceStore(),
            ),
          ],
          child: LocalizedTestApp(
            home: Scaffold(
              body: LibraryFileMenu(
                selection: LibraryOrganizationSelection(
                  query: const LibraryGalleryQuery(),
                  catalogRevision: BigInt.one,
                  allMatching: true,
                  assetIds: const [],
                ),
                enabled: true,
                onCommitted: () {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(testChinese.file));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.rename));
      await tester.pumpAndSettle();
      final list = find.byKey(const Key("file-preview-list"));
      final editor = find.byKey(const Key("file-field-1"));
      expect(
        tester.getTopRight(editor).dx,
        lessThan(tester.getTopLeft(list).dx),
      );
      expect(requested, [0]);
      final ctrl = tester.widget<ListView>(list).controller!;
      ctrl.jumpTo(ctrl.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(requested.length, lessThanOrEqualTo(3));
      expect(requested.last, greaterThan(count - 100));
      expect(
        find.byWidgetPredicate(
          (w) => w is SelectableText && w.data == "img-70136.png",
        ),
        findsOneWidget,
      );
      await tester.tap(editor);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("file-part-[abc]")));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      final submit = find.descendant(
        of: find.byType(AmeDialog),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      pendingTail.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SelectableText && (w.data ?? "").endsWith("[abc]-70136.png"),
        ),
        findsOneWidget,
      );
      final offset = ctrl.offset;
      tester.view.physicalSize = const Size(660, 570);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(list).dy,
        greaterThan(tester.getBottomLeft(editor).dy),
      );
      expect(tester.widget<ListView>(list).controller!.offset, offset);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
    },
  );

  testWidgets("rename only submits the last reviewed pattern", (tester) async {
    final backend = _Backend()
      ..summary = const LibraryFileSelectionSummary(3, 60);
    final delayed = Completer<List<LibraryFileNamingExample>>();
    backend.preview = (text) => text == "old-[NN]"
        ? delayed.future
        : Future.value(
            List.generate(
              3,
              (i) => (
                sourcePath: "source.png",
                original: "$i.png",
                destination: "preview-$text-$i.png",
              ),
            ),
          );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryFileOperationsProvider.overrideWithValue(backend),
          libraryFileTemplateStoreProvider.overrideWithValue(
            MemoryPreferenceStore(),
          ),
        ],
        child: LocalizedTestApp(
          home: Scaffold(
            body: LibraryFileMenu(
              selection: LibraryOrganizationSelection(
                query: const LibraryGalleryQuery(),
                catalogRevision: BigInt.one,
                allMatching: true,
                assetIds: const [],
              ),
              enabled: true,
              onCommitted: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(testChinese.file));
    await tester.pumpAndSettle();
    await tester.tap(find.text(testChinese.rename));
    await tester.pumpAndSettle();
    Future<void> chooseField(String id) async {
      await tester.ensureVisible(find.byKey(Key(id)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(id)));
      await tester.pumpAndSettle();
    }

    await chooseField("file-field-1");
    await chooseField("file-part-[ABC]");
    await chooseField("file-join-1");
    await chooseField("file-separator-.");
    await chooseField("file-toggle-mode");
    final input = find.byKey(const Key("file-template-field"));
    expect(
      tester.widget<TextField>(input).controller!.text,
      "[YYYY]-[MM]-[DD].[ABC]",
    );
    final submit = find.descendant(
      of: find.byType(AmeDialog),
      matching: find.byType(FilledButton),
    );
    await tester.enterText(input, "old-[NN]");
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(input, "new-[NN]");
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    delayed.complete([
      (sourcePath: "source.png", original: "a.png", destination: "old-01.png"),
    ]);
    await tester.pumpAndSettle();
    expect(backend.commands, isEmpty);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final command = backend.commands.single;
    expect(command.action, LibraryFileAction.rename);
    expect(command.template, "new-[NN]");
    expect(command.name, isNull);
    expect(command.directory, isNull);
    expect(command.rule, LibraryFileOrganizationRule.template);
  });

  testWidgets(
    "file selection uses the revision when the menu action is chosen",
    (tester) async {
      final backend = _Backend();
      final menu = LibraryPhotoContextMenu();
      final container = ProviderContainer(
        overrides: applicationTestOverrides([
          libraryControllerProvider.overrideWith(_RefreshingLibrary.new),
          libraryOrganizationProvider.overrideWithValue(
            OrganizationServiceFixture(),
          ),
          libraryFileOperationsProvider.overrideWithValue(backend),
        ]),
      );
      addTearDown(menu.dispose);
      addTearDown(container.dispose);
      final library =
          container.read(libraryControllerProvider.notifier)
              as _RefreshingLibrary;
      library.showMergedGallery();
      var current = true;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: LocalizedTestApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  child: const Text("打开菜单"),
                  onPressed: () => menu.open(
                    context: context,
                    ref: ref,
                    position: const RelativeRect.fromLTRB(10, 40, 500, 0),
                    target: organizationTarget("one"),
                    isCurrent: () => current,
                    onOpen: () {},
                    onInformation: () {},
                    onCopyPath: () {},
                    onReveal: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("打开菜单"));
      await tester.pumpAndSettle();
      library.publishRevision(BigInt.two);
      await tester.tap(find.text(testChinese.deleteAction));
      await tester.pumpAndSettle();
      final selected = backend.selections.single as LibraryFileGroupsInGallery;
      expect(selected.selection.catalogRevision, BigInt.two);
      expect(selected.selection.assetIds, ["asset-one"]);
      expect(backend.commands, isEmpty);
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text("打开菜单"));
      await tester.pumpAndSettle();
      current = false;
      await tester.tap(find.text(testChinese.deleteAction));
      await tester.pumpAndSettle();
      expect(backend.selections, hasLength(1));
      expect(backend.commands, isEmpty);
    },
  );

  testWidgets(
    "cleanup scopes and completion preserve group selection authority",
    (tester) async {
      final backend = _Backend()
        ..summary = const LibraryFileSelectionSummary(
          1,
          20,
          cleanup: LibraryDuplicateCleanupSummary(
            groups: 1,
            skippedGroups: 0,
            keptFiles: 2,
          ),
        );
      final workspace = LibraryDuplicateWorkspace(
        exact: LibraryDuplicateReviewController(ReviewFixtureService()),
        similar: LibrarySimilarReviewController(SimilarReviewFixture()),
      );
      addTearDown(workspace.dispose);
      await workspace.showView(LibraryDuplicateView.exact);
      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            libraryControllerProvider.overrideWith(ReviewFixtureLibrary.new),
            libraryFileOperationsProvider.overrideWithValue(backend),
          ]),
          child: LocalizedTestApp(
            home: Scaffold(
              body: AnimatedBuilder(
                animation: workspace,
                builder: (context, _) => Column(
                  children: [
                    LibraryDuplicateCleanupAction(workspace: workspace),
                    Expanded(
                      child: LibraryDuplicateResults(
                        workspace: workspace,
                        analyzing: false,
                        onOpen: (_, _) {},
                        onPreferExact: (_) {},
                        onLocations: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final view in [
        LibraryDuplicateView.exact,
        LibraryDuplicateView.similar,
      ]) {
        await workspace.showView(view);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        expect(
          (backend.selections.last as LibraryDuplicateCleanup).allGroups,
          isTrue,
        );
        expect(
          tester
              .widget<Checkbox>(
                find.byKey(const Key("library-file-permanent-delete")),
              )
              .value,
          isFalse,
        );
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
        await tester.pumpAndSettle();
        expect(
          find.text(view == LibraryDuplicateView.exact ? "删除重复图片" : "删除相似图片"),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        final selected = backend.selections.last as LibraryDuplicateCleanup;
        expect(selected.allGroups, isFalse);
        expect(selected.groups, hasLength(1));
        expect(
          selected.kind,
          view == LibraryDuplicateView.exact
              ? LibraryCleanupKind.exact
              : LibraryCleanupKind.similar,
        );
        expect(backend.appendedGroups.last, selected.groups);
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.isEmpty, isFalse);
        await tester.tap(
          find.text(view == LibraryDuplicateView.exact ? "查看重复图片" : "查看相似图片"),
        );
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.groups, selected.groups);
        expect(
          find.text(view == LibraryDuplicateView.exact ? "删除重复图片" : "删除相似图片"),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        expect(
          (backend.selections.last as LibraryDuplicateCleanup).groups,
          selected.groups,
        );
        await tester.tap(find.text(testChinese.cancel));
        await tester.pumpAndSettle();
        await workspace.showView(view);
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.groups, selected.groups);
        expect(
          tester
              .widget<LibraryDuplicateGroupThumbnail>(
                find.byType(LibraryDuplicateGroupThumbnail).first,
              )
              .selected,
          isTrue,
        );
        if (view == LibraryDuplicateView.similar) {
          await workspace.showView(view, degree: LibrarySimilarityDegree.broad);
          await tester.pumpAndSettle();
        } else {
          await tester.tap(find.text(testChinese.deselectPhoto));
          await tester.pumpAndSettle();
        }
        expect(workspace.cleanupSelection.isEmpty, isTrue);
        await tester.tap(
          find.text(view == LibraryDuplicateView.exact ? "查看重复图片" : "查看相似图片"),
        );
        await tester.pumpAndSettle();
        await workspace.showView(view);
        await tester.pumpAndSettle();
        expect(find.text(testChinese.deselectPhoto), findsNothing);
      }
      backend.summary = const LibraryFileSelectionSummary(
        0,
        0,
        cleanup: LibraryDuplicateCleanupSummary(
          groups: 0,
          skippedGroups: 0,
          keptFiles: 0,
        ),
      );
      await tester.tap(find.byKey(const Key("duplicate-cleanup")));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.noPhotosToDelete), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, testChinese.deleteAction),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      expect(backend.commands, isEmpty);
      backend.summary = const LibraryFileSelectionSummary(
        1,
        20,
        cleanup: LibraryDuplicateCleanupSummary(
          groups: 1,
          skippedGroups: 0,
          keptFiles: 1,
        ),
      );
      await workspace.showView(LibraryDuplicateView.exact);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      for (final published in [0, 1]) {
        backend.task.result = LibraryFileProgress(
          phase: LibraryFileTaskPhase.finished,
          total: 1,
          processed: 1,
          published: published,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key("duplicate-cleanup")));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, testChinese.deleteAction),
        );
        await tester.pumpAndSettle();
        expect(workspace.cleanupSelection.isEmpty, published > 0);
      }
      final released = Completer<void>();
      backend.task.closing = released.future;
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("duplicate-cleanup")));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, testChinese.deleteAction),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pump();
      await tester.tap(find.byType(LibraryDuplicateGroupThumbnail).first);
      await tester.pump();
      released.complete();
      await tester.pumpAndSettle();
      expect(workspace.cleanupSelection.isEmpty, isFalse);
      await workspace.showView(LibraryDuplicateView.ignored);
      await tester.pumpAndSettle();
      expect(workspace.cleanupSelection.isEmpty, isTrue);
      expect(find.byKey(const Key("duplicate-cleanup")), findsNothing);
    },
  );
  final selection = LibraryFilesAtLocations([
    LibraryOrganizationTarget(
      assetId: "asset",
      locationId: "location",
      sourceGeneration: BigInt.one,
    ),
  ]);

  test(
    "merged gallery deletion expands groups while file actions retain locations",
    () {
      final gallery = LibraryOrganizationSelection(
        query: const LibraryGalleryQuery(
          duplicateMode: LibraryGalleryDuplicateMode.merged,
        ),
        catalogRevision: BigInt.one,
        allMatching: false,
        assetIds: ["asset"],
      );
      for (final action in LibraryFileAction.values) {
        final result = selectGalleryFilesForAction(
          action: action,
          selection: gallery,
          location: selection.locations.single,
        );
        if (action == LibraryFileAction.recycle ||
            action == LibraryFileAction.deletePermanently) {
          expect(result, isA<LibraryFileGroupsInGallery>());
        } else {
          expect(
            (result as LibraryFilesAtLocations).locations,
            selection.locations,
          );
        }
      }
      expect(
        selectGalleryFilesForAction(
          action: LibraryFileAction.recycle,
          selection: gallery,
        ),
        isA<LibraryFileGroupsInGallery>(),
      );
    },
  );

  test(
    "shutdown joins the native worker and gallery before exposing completion",
    () async {
      final backend = _Backend();
      backend.task.result = const LibraryFileProgress(
        phase: LibraryFileTaskPhase.finished,
        total: 1,
        processed: 1,
        published: 1,
      );
      final released = Completer<void>();
      final refreshed = Completer<bool>();
      backend.task.closing = released.future;
      final container = ProviderContainer(
        overrides: [
          libraryFileOperationsProvider.overrideWithValue(backend),
          libraryControllerProvider.overrideWith(
            OrganizationLibraryFixture.new,
          ),
        ],
      );
      final library =
          container.read(libraryControllerProvider.notifier)
              as OrganizationLibraryFixture;
      library.pendingRefresh = refreshed;
      final actions = container.read(libraryFileActionsProvider.notifier);
      final running = actions.execute(
        LibraryFileSelectionSession(backend, selection),
        const LibraryFileCommand(LibraryFileAction.recycle),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(libraryFileActionsProvider).busy, isTrue);
      var closed = false;
      final closing = actions.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(backend.task.cancelled, isTrue);
      expect(closed, isFalse);
      released.complete();
      await Future<void>.delayed(Duration.zero);
      expect(container.read(libraryFileActionsProvider).busy, isTrue);
      expect(library.refreshes, 1);
      expect(closed, isFalse);
      refreshed.complete(true);
      final result = await running;
      expect(result?.phase, LibraryFileTaskPhase.finished);
      await closing;
      expect(
        container.read(libraryFileActionsProvider).progress!.isFinished,
        isTrue,
      );
      container.dispose();
    },
  );

  testWidgets(
    "rapid file results share publication and wait for the final gallery",
    (tester) async {
      final reads = <Completer<void>>[];
      final publication = LibraryFilePublication(() {
        final read = Completer<void>();
        reads.add(read);
        return read.future;
      });
      LibraryFileProgress progress(int count, {bool finished = false}) =>
          LibraryFileProgress(
            phase: finished
                ? LibraryFileTaskPhase.finished
                : LibraryFileTaskPhase.running,
            total: 3,
            processed: count,
            published: count,
          );
      publication.observe(progress(1));
      publication.observe(progress(2));
      expect(reads, isEmpty);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 510)),
      );
      publication.observe(progress(2));
      expect(reads, hasLength(1));
      publication.observe(progress(3, finished: true));
      var finished = false;
      final completion = publication.finish().then((_) => finished = true);
      await tester.pump();
      expect(finished, isFalse);
      reads.first.complete();
      await tester.pump();
      expect(reads, hasLength(2));
      expect(finished, isFalse);
      reads.last.complete();
      await completion;
      await publication.close();
      expect(finished, isTrue);
    },
  );

  test("a worker close failure remains actionable after stopping", () async {
    final backend = _Backend();
    final released = Completer<void>();
    backend.task.closing = released.future;
    final container = ProviderContainer(
      overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
    );
    final actions = container.read(libraryFileActionsProvider.notifier);
    final running = actions.recover([BigInt.one]);
    await Future<void>.delayed(Duration.zero);
    await actions.cancel();
    released.completeError(
      const LibraryFileFailure(
        "file_operation_worker_failed",
        "Receipt unavailable",
      ),
    );
    await running;
    final progress = container.read(libraryFileActionsProvider).progress!;
    expect(progress.phase, LibraryFileTaskPhase.needsAttention);
    expect(progress.failure?.code, "file_operation_worker_failed");
    expect(progress.processed, 1);
    container.dispose();
  });

  test(
    "closing a selection retires a late bridge handle without starting files",
    () async {
      final backend = _Backend();
      final opened = Completer<LibraryFileSelectionDraft>();
      backend.opening = opened.future;
      final session = LibraryFileSelectionSession(backend, selection);
      final result = session.execute(
        "cancelled",
        const LibraryFileCommand(LibraryFileAction.recycle),
      );
      final failure = expectLater(result, throwsA(isA<LibraryFileFailure>()));
      final closing = session.close();
      final draft = _Draft(backend);
      opened.complete(draft);
      await failure;
      await closing;
      expect(draft.closed, isTrue);
      expect(backend.commands, isEmpty);
    },
  );

  testWidgets(
    "history retry displays its new result after the worker retires",
    (tester) async {
      final backend = _Backend()..readFailure = true;
      final released = Completer<void>();
      backend.task.closing = released.future;
      LibraryFileRecord record(int id, LibraryFileRecordPhase phase) =>
          LibraryFileRecord(
            id: BigInt.from(id),
            action: LibraryFileAction.rename,
            source: r"C:\samples\before.png",
            destination: r"C:\samples\after.png",
            phase: phase,
            updatedAt: DateTime(2026, 11, 10),
            canContinueMove: false,
            canOpenRecycleBin: false,
            target: selection.locations.single,
            canRetry: phase == LibraryFileRecordPhase.failed,
          );
      final failed = record(1, LibraryFileRecordPhase.failed);
      backend.records = [failed];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
          child: LocalizedTestApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLibraryFileHistory(context),
                  child: const Text("打开记录"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("打开记录"));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.fileHistoryUnavailable), findsOneWidget);
      expect(find.text(testChinese.noFileOperations), findsNothing);
      backend.readFailure = false;
      await tester.tap(find.text(testChinese.retry));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.fileHistoryUnavailable), findsNothing);
      expect(find.textContaining("before.png"), findsOneWidget);
      await tester.tap(find.text(testChinese.retry));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), "after.png");
      await tester.tap(find.widgetWithText(FilledButton, testChinese.rename));
      await tester.pumpAndSettle();
      expect(backend.commands.single.action, LibraryFileAction.rename);
      expect(find.text(testChinese.completed), findsNothing);
      backend.records = [record(2, LibraryFileRecordPhase.published), failed];
      released.complete();
      await tester.pumpAndSettle();
      expect(find.text(testChinese.completed), findsOneWidget);
      expect(find.text(testChinese.incomplete), findsOneWidget);
    },
  );

  testWidgets(
    "each deletion requires confirmation and resets permanent deletion",
    (tester) async {
      final backend = _Backend()
        ..summary = const LibraryFileSelectionSummary(2, 40, mergedGroups: 1);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [libraryFileOperationsProvider.overrideWithValue(backend)],
          child: LocalizedTestApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => showLibraryFileAction(
                    context: context,
                    ref: ref,
                    selection: selection,
                    action: LibraryFileAction.recycle,
                  ),
                  child: const Text("打开删除确认"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("打开删除确认"));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.confirmDeleteWholeGroup(2)), findsOneWidget);
      expect(
        tester
            .widget<Checkbox>(
              find.byKey(const Key("library-file-permanent-delete")),
            )
            .value,
        isFalse,
      );
      expect(backend.commands, isEmpty);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, testChinese.deleteAction),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.text(testChinese.deletePermanently));
      await tester.pump();
      await tester.tap(
        find.widgetWithText(FilledButton, testChinese.deletePermanently),
      );
      await tester.pumpAndSettle();
      expect(
        backend.commands.single.action,
        LibraryFileAction.deletePermanently,
      );
      await tester.tap(find.text("打开删除确认"));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Checkbox>(
              find.byKey(const Key("library-file-permanent-delete")),
            )
            .value,
        isFalse,
      );
      await tester.tap(find.text(testChinese.cancel));
      await tester.pumpAndSettle();
      expect(backend.commands, hasLength(1));
      final opening = Completer<LibraryFileSelectionDraft>();
      backend.opening = opening.future;
      await tester.tap(find.text("打开删除确认"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));
      final progressFade = find
          .ancestor(
            of: find.byType(AmeLoadingIndicator),
            matching: find.byType(FadeTransition),
          )
          .first;
      final opacity = tester.widget<FadeTransition>(progressFade).opacity;
      expect(opacity.value, greaterThan(0.99));
      expect(
        tester.getCenter(find.byType(AmeLoadingIndicator)),
        tester.getCenter(find.byType(AmeDialogContent)),
      );
      expect(
        find.text(testChinese.deletePermanently).hitTestable(),
        findsNothing,
      );
      opening.completeError(
        const LibraryFileFailure(
          "organization_selection_changed",
          "Stale selection",
        ),
      );
      await tester.pump();
      expect(
        tester.widget<FadeTransition>(progressFade).opacity,
        same(opacity),
      );
      expect(opacity.value, greaterThan(0));
      expect(find.text(testChinese.back).hitTestable(), findsOneWidget);
      await tester.pumpAndSettle();
      expect(opacity.value, 0);
      expect(find.text(testChinese.selectedPhotosChanged), findsOneWidget);
      expect(find.text(testChinese.recycleWarning), findsNothing);
      expect(
        find.byKey(const Key("library-file-permanent-delete")),
        findsNothing,
      );
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(find.text(testChinese.back));
      await tester.pumpAndSettle();
      expect(backend.commands, hasLength(1));
    },
  );
}

class _RefreshingLibrary extends OrganizationLibraryFixture {
  void showMergedGallery() {
    state = state.copyWith(
      query: state.query.copyWith(
        duplicateMode: LibraryGalleryDuplicateMode.merged,
      ),
    );
  }

  void publishRevision(BigInt revision) {
    state = state.copyWith(catalogRevision: revision);
  }
}

class _ExportPicker implements DirectoryPicker {
  @override
  Future<String?> pickDirectory() async => r"C:\Destination";
}

class _Backend implements LibraryFileOperations {
  final selections = <LibraryFileSelection>[];
  final appendedGroups = <List<LibraryCleanupGroup>>[];
  final appendedIds = <List<String>>[];
  final appendedLocations = <List<LibraryOrganizationTarget>>[];
  LibraryFileSelectionSummary summary = const LibraryFileSelectionSummary(
    1,
    20,
  );
  @override
  Future<List<LibraryFileExport>> exports({
    BigInt? before,
    int limit = 40,
  }) async => const [];
  @override
  Future<LibraryFileTask> writeReport(String batchId) =>
      throw UnimplementedError();
  final task = _Task();
  final commands = <LibraryFileCommand>[];
  Future<List<LibraryFileNamingExample>> Function(String)? preview;
  Future<List<LibraryFileNamingExample>> Function(String, int, int)? page;
  List<LibraryFileRecord> records = [];
  bool readFailure = false;
  Future<LibraryFileSelectionDraft>? opening;
  @override
  Future<LibraryFileSelectionDraft> open(LibraryFileSelection selection) async {
    selections.add(selection);
    return opening ?? _Draft(this);
  }

  @override
  Future<LibraryFileTask> recover(
    List<BigInt> ids, {
    required bool continueMove,
    required LibraryFileStartAdmission admission,
  }) async {
    admission.ensureCanStart();
    return task;
  }

  @override
  Future<List<LibraryFileRecord>> history({
    BigInt? before,
    int limit = 40,
  }) async {
    if (readFailure) throw StateError("Record read failed");
    return records;
  }

  @override
  Future<void> openRecycleBin() async => throw UnimplementedError();
}

class _Draft implements LibraryFileSelectionDraft {
  _Draft(this.backend);
  final _Backend backend;
  bool closed = false;
  @override
  Future<void> appendIds(List<String> ids) async {
    backend.appendedIds.add(ids);
  }

  @override
  Future<void> appendGroups(List<LibraryCleanupGroup> groups) async {
    backend.appendedGroups.add(groups);
  }

  @override
  Future<void> appendLocations(
    List<LibraryOrganizationTarget> locations,
  ) async {
    backend.appendedLocations.add(locations);
  }

  @override
  Future<LibraryFileSelectionSummary> prepare() async => backend.summary;

  @override
  Future<List<LibraryFileNamingExample>> namingExamples(
    String template, {
    required bool rename,
    required int after,
    required int limit,
  }) =>
      backend.page?.call(template, after, limit) ??
      backend.preview?.call(template) ??
      Future.value([
        (
          sourcePath: "source.png",
          original: "photo.png",
          destination: template,
        ),
      ]);
  @override
  Future<LibraryFileTask> execute(
    String batchId,
    LibraryFileCommand command,
  ) async {
    backend.commands.add(command);
    return backend.task;
  }

  @override
  Future<LibraryFileProgress> progress() async =>
      const LibraryFileProgress(phase: LibraryFileTaskPhase.preparing);
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {
    closed = true;
  }
}

class _Task implements LibraryFileTask {
  Future<void>? closing;
  bool cancelled = false;
  LibraryFileProgress result = const LibraryFileProgress(
    phase: LibraryFileTaskPhase.finished,
    total: 1,
    processed: 1,
  );
  @override
  Future<LibraryFileProgress> progress() async => result;
  @override
  Future<void> cancel() async {
    cancelled = true;
  }

  @override
  Future<void> close() async {
    await closing;
  }
}
