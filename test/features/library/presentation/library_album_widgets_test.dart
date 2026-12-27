import "dart:async";

import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/features/library/application/library_album_pages.dart";
import "package:cedarflake_ame/features/library/application/library_album_requests.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_album_editor.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_album_picker.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/gestures.dart";
import "package:flutter/rendering.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";
import "../support/library_organization_fixture.dart";
import "../../../support/application_test_bindings.dart";

void main() {
  late OrganizationServiceFixture service;
  late OrganizationLibraryFixture library;
  late ProviderContainer container;
  setUp(() {
    service = OrganizationServiceFixture();
    library = OrganizationLibraryFixture();
    container = ProviderContainer(
      overrides: applicationTestOverrides([
        libraryOrganizationProvider.overrideWithValue(service),
        libraryControllerProvider.overrideWith(() => library),
      ]),
    );
  });
  tearDown(() => container.dispose());

  Future<void> host(
    WidgetTester tester,
    VoidCallback Function(BuildContext) open, {
    Locale locale = ameChineseLocale,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: LocalizedTestApp(
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: open(context),
                child: const Text("Open"),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Open"));
    await tester.pumpAndSettle();
  }

  for (final locale in ameSupportedLocales) {
    testWidgets("album form and actions fit enlarged $locale", (tester) async {
      tester.view.physicalSize = const Size(1100, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await host(
        tester,
        (context) =>
            () => unawaited(
              showLibraryAlbumEditor(
                context: context,
                kind: LibraryAlbumEditKind.create,
                revision: BigInt.one,
              ),
            ),
        locale: locale,
        textScale: 1.5,
      );
      final save = find.byKey(const Key("library-album-save"));
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(service.albumWrites, isEmpty);
      for (final text
          in find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(RichText),
              )
              .evaluate()) {
        final paragraph = text.renderObject! as RenderParagraph;
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: paragraph.text.toPlainText(),
        );
      }
      final input = find.byKey(const Key("library-album-name"));
      final icon = find.byKey(const Key("library-album-choose-icon"));
      final editable = tester
          .state<EditableTextState>(
            find.descendant(of: input, matching: find.byType(EditableText)),
          )
          .renderEditable;
      expect(
        tester.getRect(icon).right,
        lessThan(editable.localToGlobal(Offset.zero).dx),
      );
      await tester.enterText(input, "Landscape 日常 照片");
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(service.albumWrites, hasLength(1));
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    "album editor keeps validation in the dialog and offers the saved album",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      try {
        LibraryOrganizationReceipt? saved;
        await host(
          tester,
          (context) => () async {
            saved = await showLibraryAlbumEditor(
              context: context,
              kind: LibraryAlbumEditKind.create,
              revision: BigInt.one,
            );
          },
        );
        await tester.tap(find.byKey(const Key("library-album-save")));
        await tester.pumpAndSettle();
        expect(service.albumWrites, isEmpty);
        expect(find.text("请输入 1 至 128 个字符的相册名称。"), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key("library-album-name")),
          "Landscape",
        );
        service.saveAlbum = (_) async => throw const LibraryOrganizationFailure(
          "organization_album_name_exists",
          "internal duplicate",
        );
        await tester.tap(find.byKey(const Key("library-album-save")));
        await tester.pumpAndSettle();
        expect(find.text("已有同名相册，请换一个名字。"), findsOneWidget);
        expect(find.textContaining("internal duplicate"), findsNothing);
        expect(
          container.read(ameNotificationControllerProvider).history,
          isEmpty,
        );
        service.saveAlbum = null;
        await tester.enterText(
          find.byKey(const Key("library-album-name")),
          "Other",
        );
        await tester.pumpAndSettle();
        final surface = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate(
            (widget) => widget is Material && widget.type == MaterialType.card,
          ),
        );
        final save = find.byKey(const Key("library-album-save"));
        final collapsed = tester.getRect(surface);
        final collapsedSave = tester.getCenter(save);
        await tester.tap(find.byKey(const Key("library-album-choose-icon")));
        await tester.pump();
        expect(tester.getRect(surface), collapsed);
        await tester.pump(const Duration(milliseconds: 40));
        final opening = tester.getRect(surface);
        expect(opening.height, greaterThan(collapsed.height));
        expect(opening.center, collapsed.center);
        expect(tester.getCenter(save).dy, greaterThan(collapsedSave.dy));
        await tester.pumpAndSettle();
        final expanded = tester.getRect(surface);
        expect(expanded.height, greaterThan(opening.height));
        expect(
          tester.getTopLeft(find.byKey(const ValueKey("album-icon-album"))).dx,
          tester
              .getTopLeft(find.byKey(const Key("library-album-choose-icon")))
              .dx,
        );
        final nature = find.byKey(const ValueKey("album-icon-nature"));
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(nature));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(find.text("自然"), findsOneWidget);
        await tester.tap(nature);
        await tester.pump();
        await tester.pump();
        expect(find.text("自然"), findsNothing);
        expect(tester.getRect(surface), expanded);
        await tester.pump(const Duration(milliseconds: 40));
        final closing = tester.getRect(surface);
        expect(closing.height, lessThan(expanded.height));
        expect(closing.height, greaterThan(collapsed.height));
        expect(closing.center, collapsed.center);
        await tester.pumpAndSettle();
        expect(tester.getRect(surface), collapsed);
        expect(tester.getCenter(save), collapsedSave);
        expect(find.byKey(const ValueKey("album-icon-nature")), findsNothing);
        await tester.tap(find.byKey(const Key("library-album-save")));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key("library-album-editor")), findsNothing);
        expect(saved?.album?.name, "Other");
        expect(saved?.album?.icon, LibraryAlbumIcon.nature);
        expect(service.albumWrites[1].id, isNot(service.albumWrites[0].id));
      } finally {
        await mouse.removePointer();
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "album picker retains its selected group command until commit and retry",
    (tester) async {
      const album = LibraryOrganizationAlbum("a", "Landscape");
      service.albumItems = [album];
      final committed = Completer<LibraryOrganizationReceipt>();
      service.saveMembership = (_) => committed.future;
      final membership = LibraryAlbumMembershipSession([
        organizationTarget("one"),
      ], isMove: false);
      LibraryAlbumChoice? selected;
      await host(
        tester,
        (context) => () async {
          selected = await showLibraryAlbumPicker(
            context: context,
            actionLabel: "加入相册",
            membership: membership,
          );
        },
      );
      await tester.tap(find.byKey(const ValueKey("album-choice-a")));
      await tester.pump();
      await tester.tap(find.byKey(const Key("library-album-confirm")));
      await tester.pump();
      expect(find.text("正在保存"), findsOneWidget);
      expect(selected, isNull);
      expect(find.widgetWithText(TextButton, "取消"), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byKey(const Key("library-album-picker")), findsOneWidget);
      committed.completeError(StateError("lost acknowledgement"));
      await tester.pumpAndSettle();
      expect(find.text("尚未确认保存结果，请重试。"), findsOneWidget);
      expect(find.byKey(const Key("library-album-picker")), findsOneWidget);
      service.saveMembership = null;
      await tester.tap(find.byKey(const Key("library-album-confirm")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
      expect(selected?.album?.id, "a");
      expect(service.memberships[1].id, service.memberships[0].id);
    },
  );

  testWidgets(
    "album tray closes at commit without waiting for gallery publication",
    (tester) async {
      const album = LibraryOrganizationAlbum("a", "Landscape");
      service.albumItems = [album];
      final committed = Completer<LibraryOrganizationReceipt>();
      final refreshed = Completer<bool>();
      service.saveMembership = (_) => committed.future;
      library.pendingRefresh = refreshed;
      LibraryAlbumChoice? selected;
      await host(
        tester,
        (context) => () async {
          selected = await showLibraryAlbumPicker(
            context: context,
            actionLabel: "加入相册",
            membership: LibraryAlbumMembershipSession([
              organizationTarget("one"),
            ], isMove: false),
          );
        },
      );
      await tester.tap(find.byKey(const ValueKey("album-choice-a")));
      await tester.pump();
      await tester.tap(find.byKey(const Key("library-album-confirm")));
      await tester.pump();
      expect(find.text("正在保存"), findsOneWidget);
      committed.complete(service.receipt(service.memberships.single.id));
      await tester.pumpAndSettle();
      expect(selected?.album, album);
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
      expect(library.refreshes, 1);
      expect(refreshed.isCompleted, isFalse);
      refreshed.complete(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "bottom tray allows unchecking while keeping a single destination",
    (tester) async {
      const first = LibraryOrganizationAlbum("a", "First");
      const second = LibraryOrganizationAlbum("b", "Second");
      service.albumItems = [first, second];
      await host(
        tester,
        (context) =>
            () => showLibraryAlbumPicker(
              context: context,
              actionLabel: "移至其他相册",
              initialAlbum: first,
              currentAlbum: first,
              clearLabel: "移出相册",
            ),
      );
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text("取消"), findsNothing);
      expect(find.textContaining("已选择："), findsNothing);
      final confirm = find.byKey(const Key("library-album-confirm"));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey("album-choice-a")));
      await tester.pump();
      expect(find.text("已选择：First"), findsNothing);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey("album-choice-b")));
      await tester.pump();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey("album-choice-b")),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey("album-choice-a")),
            )
            .value,
        isFalse,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey("album-choice-a")));
      await tester.pump();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey("album-choice-b")),
            )
            .value,
        isFalse,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    },
  );

  testWidgets("a failed refresh retains choices but not stale write access", (
    tester,
  ) async {
    const album = LibraryOrganizationAlbum("a", "First");
    service.albumItems = [album];
    LibraryAlbumChoice? choice;
    await host(
      tester,
      (context) => () async {
        choice = await showLibraryAlbumPicker(
          context: context,
          actionLabel: context.l10n.choose,
        );
      },
    );
    final row = find.byKey(const Key("album-choice-a"));
    final confirm = find.byKey(const Key("library-album-confirm"));
    final create = find.byKey(const Key("library-album-create"));
    await tester.tap(row);
    await tester.pump();
    final original = tester.element(row);

    service.readAlbums = (_) async => throw StateError("read interrupted");
    container.invalidate(libraryAlbumPageProvider(null));
    await tester.pumpAndSettle();
    expect(tester.element(row), same(original));
    expect(tester.widget<CheckboxListTile>(row).value, isTrue);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(tester.widget<TextButton>(create).onPressed, isNull);

    service.readAlbums = null;
    await tester.tap(find.text(testChinese.retry));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(row).value, isTrue);
    expect(tester.widget<TextButton>(create).onPressed, isNotNull);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(choice?.album?.id, album.id);
  });

  testWidgets(
    "first album creation retains content until the refreshed page arrives",
    (tester) async {
      final refreshed = Completer<LibraryOrganizationAlbumPage>();
      var reads = 0;
      service.readAlbums = (_) async {
        if (++reads > 1) return refreshed.future;
        return LibraryOrganizationAlbumPage(
          albums: const [],
          revision: BigInt.one,
          total: 0,
        );
      };
      LibraryAlbumChoice? selected;
      await host(
        tester,
        (context) => () async {
          selected = await showLibraryAlbumPicker(
            context: context,
            actionLabel: context.l10n.choose,
          );
        },
      );
      final picker = find.byKey(const Key("library-album-picker"));
      final empty = find.text(tester.element(picker).l10n.createFirstAlbum);
      final retainedEmpty = tester.element(empty);
      await tester.tap(find.byKey(const Key("library-album-create")));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key("library-album-name")),
        "First album",
      );
      await tester.tap(find.byKey(const Key("library-album-save")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(reads, 2);
      expect(tester.element(empty), same(retainedEmpty));
      final confirm = find.byKey(const Key("library-album-confirm"));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      final album = service.albumItems.single;
      refreshed.complete(
        LibraryOrganizationAlbumPage(
          albums: [album],
          revision: BigInt.two,
          total: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(empty, findsNothing);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(ValueKey("album-choice-${album.id}")),
            )
            .value,
        isTrue,
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(selected?.album?.id, album.id);
      expect(picker, findsNothing);
    },
  );

  testWidgets("picker pages retain selection and create within the same flow", (
    tester,
  ) async {
    final requested = <String?>[];
    service.readAlbums = (after) async {
      requested.add(after);
      return LibraryOrganizationAlbumPage(
        albums: [
          LibraryOrganizationAlbum(
            after == null ? "a" : "b",
            after == null ? "First" : "Second",
          ),
        ],
        revision: BigInt.one,
        total: 2,
        nextAlbumId: after == null ? "a" : null,
      );
    };
    LibraryAlbumChoice? selected;
    await host(
      tester,
      (context) => () async {
        selected = await showLibraryAlbumPicker(
          context: context,
          actionLabel: "选择",
        );
      },
    );
    await tester.tap(find.byKey(const ValueKey("album-choice-a")));
    await tester.pump();
    await tester.tap(find.text("下一页"));
    await tester.pumpAndSettle();
    expect(find.text("Second"), findsOneWidget);
    expect(find.textContaining("已选择："), findsNothing);
    expect(requested, [null, "a"]);
    await tester.tap(find.text("上一页"));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const ValueKey("album-choice-a")),
          )
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key("library-album-create")));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key("library-album-name")),
      "New album",
    );
    await tester.tap(find.byKey(const Key("library-album-save")));
    await tester.pumpAndSettle();
    expect(find.textContaining("已选择："), findsNothing);
    await tester.tap(find.byKey(const Key("library-album-confirm")));
    await tester.pumpAndSettle();
    expect(selected?.album?.name, "New album");
    expect(service.memberships, isEmpty);
  });

  testWidgets(
    "cancel leaves membership unchanged and removal uses the full selection",
    (tester) async {
      const album = LibraryOrganizationAlbum("a", "Current");
      service.albumItems = [album];
      Future<void> open() => host(
        tester,
        (context) =>
            () => showLibraryAlbumPicker(
              context: context,
              actionLabel: "移至相册",
              clearLabel: "移出相册",
              initialAlbum: album,
              membership: LibraryAlbumMembershipSession([
                organizationTarget("one"),
                organizationTarget("two"),
              ], isMove: true),
            ),
      );
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(service.memberships, isEmpty);
      await open();
      await tester.tap(find.text("移出相册"));
      await tester.pumpAndSettle();
      expect(service.memberships.single.albumId, isNull);
      expect(service.preparedTargets.single, [
        organizationTarget("one"),
        organizationTarget("two"),
      ]);
      expect(find.byKey(const Key("library-album-picker")), findsNothing);
    },
  );
}
