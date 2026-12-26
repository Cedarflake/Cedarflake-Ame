import "dart:async";

import "package:cedarflake_ame/app/presentation/ame_dialog.dart";
import "package:cedarflake_ame/app/presentation/ame_loading_indicator.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/application/directory_picker.dart";
import "package:cedarflake_ame/features/library/application/library_file_operations.dart";
import "package:cedarflake_ame/features/library/application/library_file_selection_scope.dart";
import "package:cedarflake_ame/features/library/application/library_file_templates.dart";
import "package:cedarflake_ame/features/library/application/ports/directory_picker.dart";
import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_metadata_edit_draft.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_delete_file_action.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_file_action.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_file_menu.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../../../support/application_test_bindings.dart";
import "../../../support/duplicate_review_fixtures.dart";
import "../../../support/localized_test_app.dart";
import "../support/file_operations_fixture.dart";

void main() {
  testWidgets("shared delete action preserves admission and confirmation", (
    tester,
  ) async {
    final backend = FileOperationsFixture();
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

  testWidgets(
    "album moves default to year folders and retain other structures",
    (tester) async {
      final backend = FileOperationsFixture();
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
      final backend = FileOperationsFixture()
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
      final backend = FileOperationsFixture()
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
    final backend = FileOperationsFixture()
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
    "each deletion requires confirmation and resets permanent deletion",
    (tester) async {
      final backend = FileOperationsFixture()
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
                    selection: singlePhotoSelection(),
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

class _ExportPicker implements DirectoryPicker {
  @override
  Future<String?> pickDirectory() async => r"C:\Destination";
}
