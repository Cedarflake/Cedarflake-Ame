import "dart:async";

import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/library_catalog_commit.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_organization_actions.dart";
import "package:cedarflake_ame/features/library/application/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/application/library_organization_outcome.dart";
import "package:cedarflake_ame/features/library/application/library_selection_activity.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_organization_batch.dart";
import "package:cedarflake_ame/features/library/domain/library_review.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/gallery_selection.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_selection_actions.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_selection_progress.dart";
import "package:cedarflake_ame/features/settings/domain/album_preferences.dart";
import "package:cedarflake_ame/features/settings/domain/ame_preferences.dart";
import "package:cedarflake_ame/features/settings/application/ame_preferences.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";
import "../support/library_batch_fixture.dart";
import "../support/library_organization_fixture.dart";
import "../../../support/application_test_bindings.dart";

void main() {
  late OrganizationBatchesFixture batches;
  late OrganizationServiceFixture service;
  late ProviderContainer container;
  late ValueNotifier<bool> visible;
  late ValueNotifier<int> revision;
  late GallerySelection selection;
  late _RefreshingLibrary library;
  int committed = 0;
  const destination = LibraryOrganizationAlbum("destination", "Destination");

  setUp(() {
    batches = OrganizationBatchesFixture();
    service = OrganizationServiceFixture()..albumItems = [destination];
    visible = ValueNotifier(true);
    revision = ValueNotifier(42);
    selection = GallerySelection.empty(
      "query-42",
    ).selectAll().toggle("excluded");
    committed = 0;
    library = _RefreshingLibrary();
    container = ProviderContainer(
      overrides: applicationTestOverrides([
        libraryOrganizationBatchesProvider.overrideWithValue(batches),
        libraryOrganizationProvider.overrideWithValue(service),
        libraryControllerProvider.overrideWith(() => library),
      ]),
    );
  });
  tearDown(() {
    container.dispose();
    visible.dispose();
    revision.dispose();
  });

  Future<void> host(
    WidgetTester tester, {
    bool organizing = false,
    LibraryOrganizationQueue queue = LibraryOrganizationQueue.pending,
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: LocalizedTestApp(
          home: Scaffold(
            body: Stack(
              children: [
                ValueListenableBuilder<int>(
                  valueListenable: revision,
                  builder: (context, value, _) => ValueListenableBuilder<bool>(
                    valueListenable: visible,
                    builder: (context, show, _) => show
                        ? LibrarySelectionActions(
                            selection: selection,
                            query: LibraryGalleryQuery(
                              rootId: "source",
                              searchText: "name",
                              organizationQueue: organizing ? queue : null,
                            ),
                            catalogRevision: BigInt.from(value),
                            enabled: true,
                            onCommitted: () => committed++,
                            onCancel: () => visible.value = false,
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
                Consumer(
                  builder: (context, ref, _) {
                    final activity = ref.watch(
                      librarySelectionActivityProvider,
                    );
                    if (activity == null) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.bottomCenter,
                      child: LibrarySelectionProgress(
                        key: ObjectKey(activity.owner),
                        progress: activity.progress,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseFavorite(WidgetTester tester, bool value) async {
    await tester.tap(find.byKey(const Key("library-selection-favorite")));
    await tester.pumpAndSettle();
    if (find.byType(PopupMenuItem<bool>).evaluate().isNotEmpty) {
      await tester.tap(
        find.text(value ? testChinese.addFavorite : testChinese.removeFavorite),
      );
      await tester.pump();
    }
  }

  Future<void> favorite(WidgetTester tester, bool value) async {
    await chooseFavorite(tester, value);
    await tester.pumpAndSettle();
  }

  Future<void> albums(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key("library-selection-album")));
    await tester.pumpAndSettle();
  }

  for (final organizing in [false, true]) {
    testWidgets(
      "batch progress actions are available only during organization: $organizing",
      (tester) async {
        await host(tester, organizing: organizing);
        expect(
          find.byKey(const Key("library-review-menu-defer")),
          findsNothing,
        );
        if (organizing) {
          await tester.tap(
            find.byKey(const Key("library-review-actions-menu")),
          );
          await tester.pumpAndSettle();
          expect(find.text(testChinese.noOrganizationNeeded), findsOneWidget);
          expect(find.text(testChinese.organizeLater), findsOneWidget);
          expect(find.text(testChinese.undoAction), findsOneWidget);
          expect(find.text(testChinese.redoAction), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          expect(
            find.byKey(const Key("library-review-actions-menu")),
            findsNothing,
          );
        }
        await albums(tester);
        expect(
          find.byKey(const Key("library-album-defer")),
          organizing ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const Key("library-album-ignore")),
          organizing ? findsOneWidget : findsNothing,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(batches.batches.single.writes, isEmpty);
      },
    );
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.byKey(const Key("library-album-confirm")));
    await tester.pumpAndSettle();
  }

  for (final queue in [
    LibraryOrganizationQueue.deferred,
    LibraryOrganizationQueue.ignored,
  ]) {
    for (final tray in [false, true]) {
      testWidgets(
        "remove $queue through ${tray ? 'album tray' : 'selection controls'} restores selected groups",
        (tester) async {
          await host(tester, organizing: true, queue: queue);
          final deferred = queue == LibraryOrganizationQueue.deferred;
          if (tray) {
            await albums(tester);
            await tester.tap(
              find.byKey(
                Key(deferred ? "library-album-defer" : "library-album-ignore"),
              ),
            );
          } else {
            await tester.tap(
              find.byKey(const Key("library-review-actions-menu")),
            );
            await tester.pumpAndSettle();
            expect(
              find.text(
                deferred
                    ? testChinese.organizeLater
                    : testChinese.noOrganizationNeeded,
              ),
              findsNothing,
            );
            await tester.tap(
              find.text(
                deferred
                    ? testChinese.removeFromLater
                    : testChinese.moveToPending,
              ),
            );
          }
          await tester.pumpAndSettle();
          expect(
            (batches.batches.single.writes.single.action
                    as LibraryBatchProgressChange)
                .action,
            LibraryProgressAction.restore,
          );
          expect(batches.selections.single.query.organizationQueue, queue);
          expect(batches.selections.single.assetIds, ["excluded"]);
          expect(committed, 1);
          expect(service.writes, isEmpty);
          await tester.pump(const Duration(seconds: 6));
          await tester.pumpAndSettle();
        },
      );
    }
  }

  for (final favorites in [0, 1, 3]) {
    testWidgets(
      "favorite action resolves $favorites of three groups automatically",
      (tester) async {
        batches.create = () => OrganizationBatchFixture()
          ..summary = LibraryBatchSummary(
            groups: 3,
            favorites: favorites,
            assigned: 0,
            conflicts: 0,
          );
        await host(tester);
        expect(batches.batches.single.preparations, 1);
        expect(batches.batches.single.writes, isEmpty);
        expect(
          find.descendant(
            of: find.byKey(const Key("library-selection-favorite")),
            matching: find.text(
              favorites == 3
                  ? testChinese.removeFavorite
                  : testChinese.favorite,
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key("library-selection-favorite")));
        await tester.pumpAndSettle();
        if (favorites == 1) {
          expect(find.text(testChinese.addFavorite), findsOneWidget);
          expect(find.text(testChinese.removeFavorite), findsOneWidget);
          expect(batches.batches.single.writes, isEmpty);
          await tester.tap(find.text(testChinese.addFavorite));
          await tester.pumpAndSettle();
        } else {
          expect(find.byType(PopupMenuItem<bool>), findsNothing);
        }
        expect(batches.batches, hasLength(1));
        expect(batches.batches.single.preparations, 1);
        expect(
          (batches.batches.single.writes.single.action as LibraryBatchFavorite)
              .favorite,
          favorites != 3,
        );
        expect(committed, 1);
      },
    );
  }

  testWidgets("a changed selection retires a pending favorite command", (
    tester,
  ) async {
    final earlier = OrganizationBatchFixture()
      ..summary = const LibraryBatchSummary(
        groups: 1,
        favorites: 0,
        assigned: 0,
        conflicts: 0,
      )
      ..preparing = Completer<LibraryBatchSummary>();
    batches.create = () => earlier;
    await host(tester);
    await tester.tap(find.byKey(const Key("library-selection-favorite")));
    await tester.pump();
    final current = OrganizationBatchFixture()
      ..summary = const LibraryBatchSummary(
        groups: 1,
        favorites: 1,
        assigned: 0,
        conflicts: 0,
      );
    batches.create = () => current;
    selection = selection.toggle("another");
    await host(tester);
    earlier.preparing!.complete(earlier.summary);
    await tester.pumpAndSettle();
    expect(earlier.writes, isEmpty);
    expect(earlier.closes, 1);
    expect(find.byType(PopupMenuItem<bool>), findsNothing);
    expect(committed, 0);

    expect(find.text(testChinese.removeFavorite), findsOneWidget);
    await favorite(tester, false);
    expect(
      (current.writes.single.action as LibraryBatchFavorite).favorite,
      isFalse,
    );
    expect(committed, 1);
  });

  testWidgets(
    "dismissing a mixed favorite menu retires its prepared selection",
    (tester) async {
      await host(tester);
      await tester.tap(find.byKey(const Key("library-selection-favorite")));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(batches.batches.single.preparations, 1);
      expect(batches.batches.single.closes, 1);
      expect(batches.batches.single.writes, isEmpty);
      selection = selection.toggle("another");
      await host(tester);
      expect(find.text(testChinese.favorite), findsOneWidget);
      expect(committed, 0);
    },
  );

  for (final assigned in [0, 1, 3]) {
    testWidgets("album tray reflects $assigned assigned groups", (
      tester,
    ) async {
      batches.create = () =>
          OrganizationBatchFixture()
            ..summary = LibraryBatchSummary(
              groups: 3,
              favorites: 0,
              assigned: assigned,
              conflicts: 0,
              commonAlbum: assigned == 3 ? destination : null,
            );
      await host(tester);
      await albums(tester);
      final label = switch (assigned) {
        0 => testChinese.addToAlbum,
        3 => testChinese.moveToAnotherAlbum,
        _ => testChinese.addOrMoveToAlbum,
      };
      expect(find.widgetWithText(FilledButton, label), findsOneWidget);
      expect(
        find.text(testChinese.removeFromAlbum),
        assigned > 0 ? findsOneWidget : findsNothing,
      );
      if (assigned == 3) {
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key("library-album-confirm")),
              )
              .onPressed,
          isNull,
        );
      }
    });
  }

  testWidgets(
    "both mixed-selection favorite commands stay transient and share undo",
    (tester) async {
      await host(tester);
      await favorite(tester, true);
      await favorite(tester, false);
      expect(
        batches.selections.every((selection) => selection.allMatching),
        isTrue,
      );
      expect(batches.selections.first.assetIds, ["excluded"]);
      expect(batches.selections.first.query.rootId, "source");
      expect(
        batches.batches.map(
          (batch) =>
              (batch.writes.single.action as LibraryBatchFavorite).favorite,
        ),
        [true, false],
      );
      expect(committed, 2);
      final notifications = container.read(ameNotificationControllerProvider);
      expect(notifications.history, isEmpty);
      expect(notifications.hasUnread, isFalse);
      final notice = container.read(libraryOrganizationOutcomeProvider)!;
      expect(notice.title.resolve(testChinese), testChinese.favoriteRemoved);
      container
          .read(libraryOrganizationActionsProvider.notifier)
          .handleNotification(notice);
      await tester.pumpAndSettle();
      expect(
        service.undos.single.originalId,
        batches.batches.last.writes.single.id,
      );
      expect(batches.batches.every((batch) => batch.closes == 1), isTrue);
    },
  );

  testWidgets("mixed albums use the shared picker and remove whole groups", (
    tester,
  ) async {
    final batch = OrganizationBatchFixture()
      ..preparing = Completer<LibraryBatchSummary>();
    batches.create = () => batch;
    await host(tester);
    final controls = [
      find.byKey(const Key("library-selection-favorite")),
      find.byKey(const Key("library-selection-album")),
      find.byKey(const Key("library-cancel-selection")),
    ];
    final bounds = controls.map(tester.getRect).toList();
    await tester.tap(find.byKey(const Key("library-selection-album")));
    await tester.pump();
    final progress = find.byKey(const Key("library-selection-progress"));
    final fade = find
        .descendant(of: progress, matching: find.byType(FadeTransition))
        .first;
    expect(tester.widget<FadeTransition>(fade).opacity.value, 0);
    await tester.pump(const Duration(milliseconds: 499));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(controls.map(tester.getRect).toList(), bounds);
    expect(tester.getTopLeft(progress).dy, greaterThan(bounds.last.bottom));
    expect(
      find.descendant(
        of: find.byKey(const Key("library-selection-toolbar")),
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.descendant(
              of: progress,
              matching: find.byType(LinearProgressIndicator),
            ),
          )
          .semanticsLabel,
      testChinese.selectionProgress(testChinese.preparing, 0, 3),
    );
    batch.preparing!.complete(batch.summary);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key("library-selection-progress")), findsNothing);
    expect(find.text(testChinese.addOrMoveToAlbum), findsOneWidget);
    expect(batches.batches.single.writes, isEmpty);
    await tester.tap(find.text(testChinese.removeFromAlbum));
    await tester.pumpAndSettle();
    expect(
      (batches.batches.single.writes.single.action as LibraryBatchAlbum)
          .albumId,
      isNull,
    );
    expect(committed, 1);
    expect(find.byKey(const Key("library-album-picker")), findsNothing);
    expect(batches.batches.single.closes, 1);
    for (final control in controls) {
      expect(control.hitTestable(), findsOneWidget);
    }
  });

  testWidgets("short album preparation never displays progress", (
    tester,
  ) async {
    final batch = OrganizationBatchFixture()
      ..preparing = Completer<LibraryBatchSummary>();
    batches.create = () => batch;
    await host(tester);
    await tester.tap(find.byKey(const Key("library-selection-album")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final fade = find
        .descendant(
          of: find.byKey(const Key("library-selection-progress")),
          matching: find.byType(FadeTransition),
        )
        .first;
    expect(tester.widget<FadeTransition>(fade).opacity.value, 0);
    batch.preparing!.complete(batch.summary);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key("library-selection-progress")), findsNothing);
    expect(find.byKey(const Key("library-album-picker")), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(batch.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    "catalog publications retain explicit selection preparation and failures use notifications",
    (tester) async {
      final batch = OrganizationBatchFixture()
        ..preparing = Completer<LibraryBatchSummary>();
      batches.create = () => batch;
      selection = GallerySelection.empty("query-42").toggle("selected");
      await host(tester);
      await tester.tap(find.byKey(const Key("library-selection-album")));
      await tester.pump();
      selection = selection.rebind("query-43");
      revision.value = 43;
      await tester.pump();
      expect(batch.closes, 0);
      expect(container.read(librarySelectionActivityProvider), isNotNull);
      batch.preparing!.completeError(
        const LibraryOrganizationFailure("database_error", "fixture"),
      );
      await tester.pumpAndSettle();
      final notice = container.read(ameNotificationControllerProvider).current;
      expect(notice?.severity, AmeNotificationSeverity.error);
      expect(find.text(notice!.message.resolve(testChinese)), findsNothing);
      expect(container.read(librarySelectionActivityProvider), isNull);
      expect(batch.closes, 1);
      selection = selection.toggle("another");
      revision.value++;
      await tester.pumpAndSettle();
      expect(container.read(ameNotificationControllerProvider).current, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("conflicts require a choice even with an automatic default", (
    tester,
  ) async {
    batches.create = () => OrganizationBatchFixture()
      ..summary = const LibraryBatchSummary(
        groups: 3,
        favorites: 1,
        assigned: 1,
        conflicts: 1,
      );
    await container
        .read(amePreferencesControllerProvider.notifier)
        .update(
          const AmePreferences(
            albums: AlbumPreferences(
              askBeforeAdding: false,
              defaultAlbumId: "destination",
            ),
          ),
        );
    await host(tester);
    await albums(tester);
    expect(find.text(testChinese.selectedAlbumConflict), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key("library-album-confirm")))
          .onPressed,
      isNull,
    );
    expect(batches.batches.single.writes, isEmpty);
    await tester.tap(find.byKey(const ValueKey("album-choice-destination")));
    await confirm(tester);
    expect(
      (batches.batches.single.writes.single.action as LibraryBatchAlbum)
          .albumId,
      "destination",
    );
  });

  testWidgets(
    "create-in-picker retains the selection after its launching toolbar disappears",
    (tester) async {
      await host(tester);
      await albums(tester);
      library.afterRefresh = () => visible.value = false;
      await tester.tap(find.byKey(const Key("library-album-create")));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key("library-album-name")),
        "New album",
      );
      await tester.tap(find.byKey(const Key("library-album-save")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-selection-album")), findsNothing);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, "New album"),
            )
            .value,
        isTrue,
      );
      expect(batches.batches.single.refreshes, 1);
      expect(batches.batches.single.closes, 0);
      await confirm(tester);
      expect(batches.batches.single.writes, hasLength(1));
      expect(batches.batches.single.closes, 1);
      expect(committed, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "a valid automatic default applies the whole selection without opening a picker",
    (tester) async {
      await container
          .read(amePreferencesControllerProvider.notifier)
          .update(
            const AmePreferences(
              albums: AlbumPreferences(
                askBeforeAdding: false,
                defaultAlbumId: "destination",
              ),
            ),
          );
      await host(tester);
      await albums(tester);
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
      expect(
        (batches.batches.single.writes.single.action as LibraryBatchAlbum)
            .albumId,
        "destination",
      );
      expect(batches.batches.single.closes, 1);
      expect(committed, 1);
    },
  );

  testWidgets("unknown album saves retry the same operation in the same form", (
    tester,
  ) async {
    await host(tester);
    await albums(tester);
    final batch = batches.batches.single;
    batch.saving = (_) async => throw StateError("acknowledgement lost");
    await tester.tap(find.byKey(const ValueKey("album-choice-destination")));
    await confirm(tester);
    expect(find.text(testChinese.saveResultUnknown), findsOneWidget);
    expect(committed, 0);
    batch.saving = null;
    await confirm(tester);
    expect(batch.writes.map((write) => write.id).toSet(), hasLength(1));
    expect(batch.preparations, 1);
    expect(committed, 1);
    expect(container.read(ameNotificationControllerProvider).history, isEmpty);
  });

  testWidgets(
    "cancel during preparation retires a late result without a notification",
    (tester) async {
      final batch = OrganizationBatchFixture()
        ..summary = const LibraryBatchSummary(
          groups: 3,
          favorites: 0,
          assigned: 0,
          conflicts: 0,
        )
        ..preparing = Completer<LibraryBatchSummary>();
      batches.create = () => batch;
      await host(tester);
      await tester.tap(find.byKey(const Key("library-selection-favorite")));
      await tester.pump();
      visible.value = false;
      await tester.pump();
      batch.preparing!.complete(batch.summary);
      await tester.pumpAndSettle();
      expect(batch.writes, isEmpty);
      expect(batch.closes, 1);
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
      expect(committed, 0);
    },
  );

  testWidgets(
    "cancel during a batch save waits for cancellation before closing",
    (tester) async {
      final saving = Completer<LibraryOrganizationReceipt>();
      await host(tester);
      await albums(tester);
      final batch = batches.batches.single;
      batch.saving = (_) => saving.future;
      batch.onClose = () => saving.completeError(
        const LibraryOrganizationFailure(
          "organization_selection_cancelled",
          "cancelled",
        ),
      );
      await tester.tap(find.byKey(const ValueKey("album-choice-destination")));
      await tester.pump();
      await tester.tap(find.byKey(const Key("library-album-confirm")));
      await tester.pump();
      expect(find.text(testChinese.saving), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
      expect(batch.closes, 1);
      expect(committed, 0);
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
    },
  );

  testWidgets(
    "a commit that wins cancellation still publishes its receipt and undo",
    (tester) async {
      final saving = Completer<LibraryOrganizationReceipt>();
      await host(tester);
      await albums(tester);
      final batch = batches.batches.single;
      batch.saving = (_) => saving.future;
      batch.onClose = () =>
          saving.complete(batch.receipt(batch.writes.single.id));
      await tester.tap(find.byKey(const ValueKey("album-choice-destination")));
      await tester.pump();
      await tester.tap(find.byKey(const Key("library-album-confirm")));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
      expect(committed, 1);
      expect(
        container.read(libraryOrganizationOutcomeProvider)?.actionId,
        "organization.undo",
      );
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
    },
  );
}

class _RefreshingLibrary extends OrganizationLibraryFixture {
  VoidCallback? afterRefresh;
  @override
  Future<bool> refreshCurrentQuery({LibraryCatalogCommit? change}) async {
    final result = await super.refreshCurrentQuery(change: change);
    afterRefresh?.call();
    return result;
  }
}
