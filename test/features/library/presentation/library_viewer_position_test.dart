import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/directory_picker.dart";
import "package:cedarflake_ame/features/library/application/directory_picker.dart";
import "package:cedarflake_ame/features/library/application/library_platform_actions.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/ports/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/ports/library_platform_actions.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/ports/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/library_synchronization.dart";
import "package:cedarflake_ame/features/library/application/ports/library_synchronization.dart";
import "package:cedarflake_ame/features/library/application/library_update_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/domain/library_synchronization_models.dart";
import "package:cedarflake_ame/features/library/presentation/library_strings.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_image_viewer.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_photo_tile.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_viewer_image.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";
import "../support/library_query_snapshot_fixture.dart";
import "../../../support/application_test_bindings.dart";

void main() {
  testWidgets("preserves gallery position after closing the image viewer", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(_libraryState()),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final photoWall = find.byKey(const Key("library-photo-wall"));
    await tester.drag(photoWall, const Offset(0, -1200));
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: photoWall,
      matching: find.byType(Scrollable),
    );
    final positionBefore = tester.state<ScrollableState>(scrollable).position;
    final offsetBefore = positionBefore.pixels;
    expect(offsetBefore, greaterThan(0));

    final tile = find.byType(LibraryPhotoTile).hitTestable().first;
    final tileRect = tester.getRect(tile);
    await tester.tapAt(tileRect.topLeft + const Offset(16, 16));
    await tester.pump();
    final backButton = find.byKey(const Key("viewer-back-button"));
    expect(backButton, findsOneWidget);
    await tester.tap(backButton);
    await tester.pump();

    final restoredScrollable = find.descendant(
      of: find.byKey(const Key("library-photo-wall")),
      matching: find.byType(Scrollable),
    );
    final positionAfter = tester
        .state<ScrollableState>(restoredScrollable)
        .position;
    expect(identical(positionAfter, positionBefore), isTrue);
    expect(positionAfter.pixels, closeTo(offsetBefore, 0.01));
  });

  testWidgets("reveals the active viewer file after adjacent navigation", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final platformActions = _RecordingPlatformActions();

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(
            _libraryState(
              assetCount: 2,
              sourceRoot: r"\\?\G:\CloudLibrary\图片",
              displayRoot: r"G:\CloudLibrary\图片",
            ),
          ),
          libraryPlatformActionsProvider.overrideWithValue(platformActions),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final openingTile = find.byType(LibraryPhotoTile).hitTestable().first;
    final openingTileRect = tester.getRect(openingTile);
    await tester.tapAt(openingTileRect.topLeft + const Offset(16, 16));
    await tester.pump();
    await _revealCurrentViewerFile(tester);
    expect(platformActions.revealedFiles, [r"\\?\G:\CloudLibrary\图片\0.jpg"]);

    await tester.tap(find.byKey(const Key("viewer-next")));
    await tester.pump();
    await _revealCurrentViewerFile(tester);
    expect(platformActions.revealedFiles, [
      r"\\?\G:\CloudLibrary\图片\0.jpg",
      r"\\?\G:\CloudLibrary\图片\1.jpg",
    ]);
  });

  testWidgets(
    "refreshes a catalog revision already published before screen subscription",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final initialAsset = initialState.assets.single;
      final renamedAsset = _assetAtPath(
        initialAsset,
        locationId: "location-renamed-before-subscription",
        relativePath: "renamed-before-subscription.jpg",
      );
      final catalog = _SynchronizationViewerCatalog(
        LibrarySnapshot(
          catalogPath: initialState.catalogPath ?? "",
          revision: BigInt.two,
          queryId: initialState.queryId,
          roots: initialState.roots,
          assets: [renamedAsset],
        ),
      );
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.two),
      );
      addTearDown(synchronization.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await _pumpSynchronizationRefresh(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      final refreshedState = container.read(libraryControllerProvider);
      expect(refreshedState.catalogRevision, BigInt.two);
      expect(
        refreshedState.assets.single.locationId,
        "location-renamed-before-subscription",
      );
    },
  );

  testWidgets(
    "synchronization refresh failure stops automatic retries and stays visible",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final catalog = _FailingSynchronizationCatalog();
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.two),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(catalog.loadCount, 1);
      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );

      synchronization.publish(
        LibrarySynchronizationSnapshot(
          isRunning: true,
          catalogRevision: BigInt.two,
          appliedMutationCount: 0,
          roots: const {},
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(catalog.loadCount, 1);

      await tester.tap(find.byKey(const Key("notification-primary-action")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(catalog.loadCount, 2);
      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "newer synchronization revisions coalesce after an in-flight failure",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final catalog = _HeldFailureSynchronizationCatalog(
        _snapshotFromState(initialState, revision: BigInt.from(4)),
      );
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.two),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(catalog.loadCount, 1);

      synchronization.publish(_synchronizationSnapshot(BigInt.from(3)));
      synchronization.publish(_synchronizationSnapshot(BigInt.from(4)));
      await tester.pump();
      catalog.failHeldLoad();
      await _pumpSynchronizationRefresh(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      expect(catalog.loadCount, 2);
      expect(
        container.read(libraryControllerProvider).catalogRevision,
        BigInt.from(4),
      );
      expect(find.text(testChinese.galleryDisplayReloadPending), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      expect(catalog.loadCount, 2);
    },
  );

  testWidgets(
    "automatic recovery dismisses stale warnings while retaining failure history",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _needsReconciliationSnapshot(),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);
      final catalog = _SynchronizationViewerCatalog(
        _snapshotFromState(initialState, revision: BigInt.two),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      expect(find.text("“Pictures”更新受阻"), findsOneWidget);
      expect(
        find.text(testChinese.synchronizationMonitoringAccessDenied),
        findsOneWidget,
      );
      expect(find.textContaining("阶段："), findsNothing);
      expect(find.textContaining("3 项等待处理"), findsOneWidget);
      expect(find.textContaining("2 项更新尚未完成"), findsOneWidget);
      expect(find.textContaining("2 项等待重试"), findsNothing);
      expect(find.textContaining("尚有未核对的图库变化"), findsNothing);

      synchronization.publish(_automaticRecoverySnapshot());
      await tester.pump();

      expect(find.text("“Pictures”更新受阻"), findsNothing);
      expect(
        find.text(testChinese.synchronizationCapacityExceeded),
        findsNothing,
      );
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsNothing,
      );

      synchronization.publish(_persistenceFailureSnapshot());
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      final failureHistory = container
          .read(ameNotificationControllerProvider)
          .history;
      expect(failureHistory, hasLength(2));
      final monitoringFailure = failureHistory.singleWhere(
        (entry) =>
            entry.technicalCode == "change_source_callback_access_denied",
      );
      final persistenceFailure = failureHistory.singleWhere(
        (entry) => entry.technicalCode == "catalog_database_busy",
      );
      expect(monitoringFailure.isActive, isFalse);
      expect(persistenceFailure.isActive, isTrue);

      synchronization.publish(_persistenceFailureSnapshot());
      await tester.pump();
      expect(
        container.read(ameNotificationControllerProvider).history,
        hasLength(2),
      );
      expect(
        container
            .read(ameNotificationControllerProvider)
            .history
            .singleWhere(
              (entry) => entry.technicalCode == "catalog_database_busy",
            )
            .id,
        persistenceFailure.id,
      );

      synchronization.publish(_synchronizedRootSnapshot());
      await tester.pump();
      expect(
        container
            .read(ameNotificationControllerProvider)
            .history
            .where((entry) => entry.isActive),
        isEmpty,
      );

      expect(find.text("“Pictures”更新受阻"), findsNothing);
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsNothing,
      );

      expect(
        find.bySemanticsLabel(testChinese.notificationsUnread),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key("notification-history-button")));
      await tester.pumpAndSettle();

      expect(
        container.read(ameNotificationControllerProvider).hasUnread,
        isFalse,
      );
      expect(
        find.byKey(Key("notification-history-item-${monitoringFailure.id}")),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(Key("notification-history-item-${persistenceFailure.id}")),
      );
      await tester.pumpAndSettle();

      expect(find.text("catalog_database_busy"), findsOneWidget);
      expect(find.text(r"C:\Pictures"), findsWidgets);

      await tester.tap(find.text("关闭"));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(testChinese.notificationsRead),
        findsOneWidget,
      );
      expect(scanner.scanCount, 0);
    },
  );

  testWidgets(
    "unfinished first import shows gallery guidance without a duplicate notification",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const initialState = LibraryState(
        status: LibraryStatus.completed,
        roots: [
          LibraryRoot(
            id: "root-1",
            path: "C:\\Pictures",
            displayPath: "C:\\Pictures",
            createdUnixMs: 1,
            assetCount: 0,
            issueCount: 0,
            availability: LibraryRootAvailability.unknown,
          ),
        ],
      );
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _firstImportRequiredSnapshot(),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(
              _SynchronizationViewerCatalog(_snapshotFromState(initialState)),
            ),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      expect(
        find.text(
          LibraryStrings.firstImportRequiredTitle(
            "Pictures",
          ).resolve(testChinese),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const Key("library-first-import-state")),
        findsOneWidget,
      );
      expect(find.text(testChinese.firstImportGalleryDetail), findsOneWidget);
      expect(find.text("“Pictures”更新受阻"), findsNothing);
      expect(
        find.textContaining(
          "阶段：${testChinese.synchronizationUpdateIncomplete}",
        ),
        findsNothing,
      );
      expect(find.text(testChinese.synchronizationEvidenceGap), findsNothing);
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsNothing,
      );
      expect(scanner.scanCount, 0);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
      expect(
        container.read(libraryControllerProvider).roots.single.activeScanId,
        isNull,
      );
    },
  );

  testWidgets("legacy survivor exposes durable recovery guidance", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final scanner = _HeldLibraryScanner();
    final synchronization = _TestLibrarySynchronization(
      _legacyRecoveryAuthorityMissingSnapshot(),
    );
    addTearDown(synchronization.dispose);
    addTearDown(scanner.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(
            _libraryState(assetCount: 1),
          ),
          libraryScannerProvider.overrideWithValue(scanner),
          librarySynchronizationProvider.overrideWithValue(synchronization),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    expect(
      find.text(testChinese.synchronizationLegacyRecoveryAuthorityMissing),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key("notification-primary-action")),
      findsOneWidget,
    );
  });

  testWidgets(
    "explicit recovery claim announces and starts a manual library update",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _explicitRecoveryRequiredSnapshot(),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
            libraryUpdateConfiguredRootsProvider.overrideWithValue(
              initialState.roots,
            ),
            libraryUpdatePrimaryBusyProvider.overrideWithValue(false),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      expect(
        find.text(testChinese.synchronizationLegacyRecoveryAuthorityMissing),
        findsOneWidget,
      );
      final updateAction = find.byKey(const Key("notification-primary-action"));
      expect(updateAction, findsOneWidget);
      expect(find.text(testChinese.updateLibrary), findsOneWidget);
      expect(
        tester.getSemantics(updateAction),
        matchesSemantics(
          label: testChinese.updateLibrary,
          isButton: true,
          hasEnabledState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );

      await tester.tap(updateAction);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key("library-update-dialog")), findsOneWidget);
      expect(scanner.scanCount, 0);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey("library-update-root-root-1")),
            )
            .value,
        isTrue,
      );

      await tester.tap(find.byKey(const Key("library-update-confirm")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(scanner.scanCount, 1);
      expect(
        find.byKey(const Key("library-update-task-surface")),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "catalog persistence failure is reported without starting a manual scan",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _persistenceFailureSnapshot(),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);
      final catalog = _SynchronizationViewerCatalog(
        _snapshotFromState(initialState, revision: BigInt.two),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      expect(find.text("“Pictures”更新受阻"), findsOneWidget);
      expect(
        find.text(testChinese.synchronizationPersistenceFailed),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsNothing,
      );
      expect(scanner.scanCount, 0);

      await tester.tap(find.byKey(const Key("notification-history-button")));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key("notification-history-item-ame-notification-1")),
      );
      await tester.pumpAndSettle();

      expect(find.text("catalog_database_busy"), findsOneWidget);
      expect(find.text(r"C:\Pictures"), findsWidgets);
      expect(scanner.scanCount, 0);
    },
  );

  testWidgets("normal synchronization and convergence remain silent", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final initialState = _libraryState(assetCount: 1);
    final scanner = _HeldLibraryScanner();
    final synchronization = _TestLibrarySynchronization(
      _automaticRecoverySnapshot(),
    );
    addTearDown(synchronization.dispose);
    addTearDown(scanner.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(initialState),
          libraryCatalogProvider.overrideWithValue(
            _SynchronizationViewerCatalog(_snapshotFromState(initialState)),
          ),
          libraryScannerProvider.overrideWithValue(scanner),
          librarySynchronizationProvider.overrideWithValue(synchronization),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AmeApp)),
    );
    expect(container.read(ameNotificationControllerProvider).history, isEmpty);

    synchronization.publish(_synchronizedRootSnapshot());
    await tester.pump();

    expect(container.read(ameNotificationControllerProvider).history, isEmpty);
    expect(scanner.scanCount, 0);
  });

  testWidgets(
    "healthy live-only capability is reported once and yields to a blocked root",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final synchronization = _TestLibrarySynchronization(
        _liveOnlySynchronizedRootSnapshot(),
      );
      final catalog = _SynchronizationViewerCatalog(
        _snapshotFromState(initialState),
      );
      final scanner = _HeldLibraryScanner();
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      final firstNotification = container
          .read(ameNotificationControllerProvider)
          .history
          .single;
      expect(
        firstNotification.title.resolve(testChinese),
        testChinese.manualUpdateNotice,
      );
      expect(
        firstNotification.message.resolve(testChinese),
        testChinese.manualUpdateDetail,
      );
      expect(firstNotification.severity, AmeNotificationSeverity.info);
      expect(firstNotification.dedupeKey, "library.liveOnlyCapability");
      expect(firstNotification.isPersistent, isFalse);
      expect(firstNotification.isActive, isTrue);
      final libraryState = container.read(libraryControllerProvider);
      expect(libraryState.errorMessage, isNull);
      expect(libraryState.status, LibraryStatus.completed);
      expect(find.byKey(const Key("library-task-surface")), findsNothing);
      expect(find.byKey(const Key("ame-notification-surface")), findsOneWidget);
      expect(find.text(testChinese.manualUpdateNotice), findsOneWidget);

      for (var poll = 0; poll < 4; poll += 1) {
        synchronization.publish(_liveOnlySynchronizedRootSnapshot());
        await tester.pump(const Duration(milliseconds: 250));
      }

      final repeatedState = container.read(ameNotificationControllerProvider);
      expect(repeatedState.history, hasLength(1));
      expect(repeatedState.history.single.id, firstNotification.id);
      expect(
        repeatedState.history.single.occurredAt,
        firstNotification.occurredAt,
      );

      synchronization.publish(_needsReconciliationSnapshot());
      await tester.pumpAndSettle();

      final blockedState = container.read(ameNotificationControllerProvider);
      expect(blockedState.history, hasLength(2));
      final liveOnlyNotification = blockedState.history.singleWhere(
        (entry) => entry.id == firstNotification.id,
      );
      expect(liveOnlyNotification.isActive, isFalse);
      expect(
        blockedState.current?.technicalCode,
        "change_source_callback_access_denied",
      );
      expect(blockedState.current?.isPersistent, isTrue);
      expect(find.byKey(const Key("ame-notification-surface")), findsOneWidget);
      expect(find.text("“Pictures”更新受阻"), findsOneWidget);
    },
  );

  testWidgets("root generation change resolves the prior blocked condition", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final initialState = _libraryState(assetCount: 1);
    final synchronization = _TestLibrarySynchronization(
      _needsReconciliationSnapshot(),
    );
    addTearDown(synchronization.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: applicationTestOverrides([
          initialLibraryStateProvider.overrideWithValue(initialState),
          libraryCatalogProvider.overrideWithValue(
            _SynchronizationViewerCatalog(_snapshotFromState(initialState)),
          ),
          librarySynchronizationProvider.overrideWithValue(synchronization),
        ]),
        child: const AmeApp(),
      ),
    );
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AmeApp)),
    );
    expect(
      container.read(ameNotificationControllerProvider).history.single.isActive,
      isTrue,
    );

    synchronization.publish(_automaticRecoverySnapshot(generation: BigInt.two));
    await tester.pump();

    final notifications = container.read(ameNotificationControllerProvider);
    expect(notifications.history, hasLength(1));
    expect(notifications.history.single.isActive, isFalse);
    expect(notifications.pendingIds, isEmpty);
  });

  testWidgets(
    "scan feedback takes priority over a pending synchronization failure",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final catalog = _FailOnceSynchronizationCatalog(
        _snapshotFromState(initialState),
      );
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.two),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
            libraryUpdateConfiguredRootsProvider.overrideWithValue(
              initialState.roots,
            ),
            libraryUpdatePrimaryBusyProvider.overrideWithValue(false),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      container.read(libraryUpdateControllerProvider.notifier).startUpdates(
        const ["root-1"],
      );
      final scanId = scanner.scanId;
      expect(scanId, isNotNull);
      scanner.add(
        LibraryScanStarted(
          scanId: scanId!,
          rootPath: r"C:\Pictures",
          itemLimit: null,
          entryLimit: null,
        ),
      );
      scanner.add(
        const LibraryScanProgress(
          visitedEntries: 128,
          acceptedItems: 64,
          issueCount: 0,
        ),
      );
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(const Key("library-update-task-surface")),
          matching: find.text("正在更新"),
        ),
        findsOneWidget,
      );
      expect(find.text("已检查 128 个文件 · 已找到 64 张图片"), findsOneWidget);
      expect(find.bySemanticsLabel("取消更新 Pictures"), findsOneWidget);
      expect(find.byKey(const Key("library-pause-button")), findsNothing);
      expect(find.text(testChinese.galleryDisplayReloadPending), findsNothing);

      scanner.add(
        LibraryScanCompleted(
          assetCount: 64,
          issueCount: 0,
          catalogPath: initialState.catalogPath ?? "",
          wasLimited: false,
        ),
      );
      await scanner.close();
      await tester.pump();
      await tester.pump();

      expect(find.text("图库更新"), findsOneWidget);
      expect(find.text("更新完成"), findsOneWidget);
      expect(
        find.byKey(const Key("library-update-dismiss-terminal")),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel("重试更新 Pictures"), findsNothing);

      await tester.tap(
        find.byKey(const Key("library-update-dismiss-terminal")),
      );
      await tester.pump();

      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "failed scan feedback can be acknowledged before synchronization retry",
    (tester) => _verifyTerminalScanFeedbackAcknowledgement(
      tester,
      terminalUpdate: const LibraryScanFailed(
        code: "catalog_database_busy",
        message: "The catalog database remained busy after waiting",
      ),
      terminalTitle: "更新失败",
      canRetry: true,
    ),
  );

  testWidgets(
    "cancelled scan feedback can be acknowledged before synchronization retry",
    (tester) => _verifyTerminalScanFeedbackAcknowledgement(
      tester,
      terminalUpdate: const LibraryScanCancelled(
        acceptedItems: 0,
        issueCount: 0,
      ),
      terminalTitle: "已取消",
      canRetry: false,
    ),
  );

  testWidgets(
    "pre-scan failure can be acknowledged before synchronization retry",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final catalog = _FailingSynchronizationCatalog();
      final scanner = _HeldLibraryScanner();
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.two),
      );
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            directoryPickerProvider.overrideWithValue(
              const _FailingDirectoryPicker(),
            ),
            libraryCatalogProvider.overrideWithValue(catalog),
            libraryScannerProvider.overrideWithValue(scanner),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      final originalState = container.read(libraryControllerProvider);
      await container
          .read(libraryControllerProvider.notifier)
          .chooseDirectoryAndScan();
      await tester.pump();

      final failedState = container.read(libraryControllerProvider);
      expect(failedState.status, LibraryStatus.failed);
      expect(failedState.scanId, isNull);
      expect(scanner.scanCount, 0);
      expect(find.text("添加目录失败"), findsOneWidget);
      expect(find.byKey(const Key("library-retry-button")), findsOneWidget);
      expect(
        find.byKey(const Key("library-task-dismiss-button")),
        findsOneWidget,
      );
      expect(find.text(testChinese.galleryDisplayReloadPending), findsNothing);

      await tester.tap(find.byKey(const Key("library-task-dismiss-button")));
      await tester.pump();

      final acknowledgedState = container.read(libraryControllerProvider);
      expect(acknowledgedState.status, LibraryStatus.completed);
      expect(acknowledgedState.roots, originalState.roots);
      expect(acknowledgedState.assets, originalState.assets);
      expect(acknowledgedState.catalogRevision, originalState.catalogRevision);
      expect(acknowledgedState.errorMessage, isNull);
      expect(find.text("添加目录失败"), findsNothing);
      expect(
        find.text(testChinese.galleryDisplayReloadPending),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key("notification-primary-action")));
      await _pumpSynchronizationRefresh(tester);

      expect(catalog.loadCount, 2);
      expect(scanner.scanCount, 0);
    },
  );

  testWidgets(
    "keeps the preferred viewer location until authoritative lookup resolves it",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final baseState = _libraryState(assetCount: 1);
      final firstLocation = baseState.assets.single;
      final preferredLocation = _assetAtPath(
        firstLocation,
        locationId: "location-preferred",
        relativePath: "preferred.jpg",
      );
      final initialState = _stateWithAssets(baseState, [
        firstLocation,
        preferredLocation,
      ]);
      final initialSnapshot = LibrarySnapshot(
        catalogPath: initialState.catalogPath ?? "",
        revision: BigInt.one,
        queryId: initialState.queryId,
        roots: initialState.roots,
        assets: initialState.assets,
      );
      final catalog = _SynchronizationViewerCatalog(initialSnapshot);
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.one),
      );
      addTearDown(synchronization.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pumpAndSettle();

      final preferredTile = find.byWidgetPredicate(
        (widget) =>
            widget is LibraryPhotoTile &&
            widget.asset.locationId == preferredLocation.locationId,
      );
      final preferredTileRect = tester.getRect(preferredTile);
      await tester.tapAt(preferredTileRect.topLeft + const Offset(16, 16));
      await tester.pump();
      expect(find.text("preferred.jpg"), findsOneWidget);

      catalog.snapshot = LibrarySnapshot(
        catalogPath: initialSnapshot.catalogPath,
        revision: BigInt.two,
        queryId: initialSnapshot.queryId,
        roots: initialSnapshot.roots,
        assets: [firstLocation],
        queryAnchorResolution: const LibraryQueryAnchorResolution(
          requestedLocationId: "location-preferred",
          locationId: "location-0",
          ordinal: 0,
          windowStartItemOffset: 0,
        ),
      );
      synchronization.publish(_synchronizationSnapshot(BigInt.two));
      await _pumpSynchronizationRefresh(tester);

      expect(catalog.requestedLocationIds, ["location-preferred"]);
      expect(catalog.preferredLocationIds, ["location-preferred"]);
      expect(find.byKey(const Key("viewer-back-button")), findsOneWidget);
      expect(find.text("0.jpg"), findsOneWidget);
    },
  );

  testWidgets(
    "stale asset lookup cannot replace newer same-asset viewer navigation",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final baseState = _libraryState(assetCount: 1);
      final firstLocation = baseState.assets.single;
      final secondLocation = _assetAtPath(
        firstLocation,
        locationId: "location-second",
        relativePath: "second.jpg",
      );
      final initialState = _stateWithAssets(baseState, [
        firstLocation,
        secondLocation,
      ]);
      final initialSnapshot = LibrarySnapshot(
        catalogPath: initialState.catalogPath ?? "",
        revision: BigInt.one,
        queryId: initialState.queryId,
        roots: initialState.roots,
        assets: initialState.assets,
      );
      final catalog = _SynchronizationViewerCatalog(initialSnapshot);
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.one),
      );
      addTearDown(synchronization.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pumpAndSettle();

      final firstTile = find.byWidgetPredicate(
        (widget) =>
            widget is LibraryPhotoTile &&
            widget.asset.locationId == firstLocation.locationId,
      );
      final firstTileRect = tester.getRect(firstTile);
      await tester.tapAt(firstTileRect.topLeft + const Offset(16, 16));
      await tester.pump();
      expect(find.text("0.jpg"), findsOneWidget);

      catalog.snapshot = LibrarySnapshot(
        catalogPath: initialSnapshot.catalogPath,
        revision: BigInt.two,
        queryId: initialSnapshot.queryId,
        roots: initialSnapshot.roots,
        assets: [firstLocation, secondLocation],
        queryAnchorResolution: const LibraryQueryAnchorResolution(
          requestedLocationId: "location-0",
          locationId: "location-0",
          ordinal: 0,
          windowStartItemOffset: 0,
        ),
      );
      catalog.holdNextAssetLookup();
      synchronization.publish(_synchronizationSnapshot(BigInt.two));
      await tester.pump(const Duration(milliseconds: 100));
      expect(catalog.preferredLocationIds, ["location-0"]);

      await tester.tap(find.byKey(const Key("viewer-next")));
      await tester.pump();
      expect(find.text("second.jpg"), findsOneWidget);

      catalog.completeHeldAssetLookup(firstLocation);
      await _pumpSynchronizationRefresh(tester);

      expect(find.byKey(const Key("viewer-back-button")), findsOneWidget);
      expect(find.text("second.jpg"), findsOneWidget);
      expect(find.text("0.jpg"), findsNothing);
    },
  );

  testWidgets(
    "synchronization retains the viewer through rename, replacement and removal",
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final initialState = _libraryState(assetCount: 1);
      final initialAsset = initialState.assets.single;
      final initialSnapshot = LibrarySnapshot(
        catalogPath: initialState.catalogPath ?? "",
        revision: initialState.catalogRevision ?? BigInt.one,
        queryId: initialState.queryId,
        roots: initialState.roots,
        assets: initialState.assets,
      );
      final catalog = _SynchronizationViewerCatalog(initialSnapshot);
      final synchronization = _TestLibrarySynchronization(
        _synchronizationSnapshot(BigInt.one),
      );
      addTearDown(synchronization.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: applicationTestOverrides([
            initialLibraryStateProvider.overrideWithValue(initialState),
            libraryCatalogProvider.overrideWithValue(catalog),
            librarySynchronizationProvider.overrideWithValue(synchronization),
          ]),
          child: const AmeApp(),
        ),
      );
      await tester.pumpAndSettle();

      final openingTile = find.byType(LibraryPhotoTile).hitTestable().first;
      final openingTileRect = tester.getRect(openingTile);
      await tester.tapAt(openingTileRect.topLeft + const Offset(16, 16));
      await tester.pump();
      expect(find.byKey(const Key("viewer-back-button")), findsOneWidget);
      expect(find.text("0.jpg"), findsOneWidget);

      final renamedAsset = _assetAtPath(
        initialAsset,
        locationId: "location-renamed",
        relativePath: "renamed.jpg",
      );
      catalog.snapshot = LibrarySnapshot(
        catalogPath: initialSnapshot.catalogPath,
        revision: BigInt.two,
        queryId: initialSnapshot.queryId,
        roots: initialSnapshot.roots,
        assets: [renamedAsset],
        queryAnchorResolution: const LibraryQueryAnchorResolution(
          requestedLocationId: "location-0",
          locationId: "location-renamed",
          ordinal: 0,
          windowStartItemOffset: 0,
        ),
      );
      synchronization.publish(_synchronizationSnapshot(BigInt.two));
      await _pumpSynchronizationRefresh(tester);

      expect(find.byKey(const Key("viewer-back-button")), findsOneWidget);
      expect(find.text("renamed.jpg"), findsOneWidget);
      expect(catalog.requestedLocationIds, ["location-0"]);
      expect(catalog.preferredLocationIds, ["location-0"]);

      final imageViewport = tester.getRect(find.byType(LibraryViewerImage));
      final changedAsset = _assetAtPath(
        renamedAsset,
        locationId: renamedAsset.locationId,
        relativePath: renamedAsset.relativePath,
        sourceGeneration: BigInt.two,
      );
      catalog.snapshot = LibrarySnapshot(
        catalogPath: initialSnapshot.catalogPath,
        revision: BigInt.from(3),
        queryId: initialSnapshot.queryId,
        roots: initialSnapshot.roots,
        assets: [changedAsset],
      );
      synchronization.publish(_synchronizationSnapshot(BigInt.from(3)));
      await _pumpSynchronizationRefresh(tester);

      expect(find.text(testChinese.viewerSourceChanged), findsOneWidget);
      expect(tester.getRect(find.byType(LibraryViewerImage)), imageViewport);
      expect(
        tester
            .widget<LibraryImageViewer>(find.byType(LibraryImageViewer))
            .asset
            .sourceGeneration,
        BigInt.one,
      );
      await tester.tap(find.byKey(const Key("viewer-source-action")));
      await tester.pump();
      expect(find.text(testChinese.viewerSourceChanged), findsNothing);
      expect(
        tester
            .widget<LibraryImageViewer>(find.byType(LibraryImageViewer))
            .asset
            .sourceGeneration,
        BigInt.two,
      );

      final fallbackAsset = _assetAtPath(
        initialAsset,
        assetId: "asset-fallback",
        locationId: "location-fallback",
        relativePath: "fallback.jpg",
      );
      catalog.snapshot = LibrarySnapshot(
        catalogPath: initialSnapshot.catalogPath,
        revision: BigInt.from(4),
        queryId: initialSnapshot.queryId,
        roots: initialSnapshot.roots,
        assets: [fallbackAsset],
        queryAnchorResolution: const LibraryQueryAnchorResolution(
          requestedLocationId: "location-renamed",
          locationId: "location-fallback",
          ordinal: 0,
          windowStartItemOffset: 0,
        ),
      );
      synchronization.publish(_synchronizationSnapshot(BigInt.from(4)));
      await _pumpSynchronizationRefresh(tester);

      expect(find.byKey(const Key("viewer-back-button")), findsOneWidget);
      expect(find.text(testChinese.viewerSourceMissing), findsOneWidget);
      final removedViewer = tester.widget<LibraryImageViewer>(
        find.byType(LibraryImageViewer),
      );
      expect(removedViewer.position, isNull);
      expect(removedViewer.onPrevious, isNull);
      expect(removedViewer.onNext, isNull);
      await tester.tap(find.byKey(const Key("viewer-source-action")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("viewer-back-button")), findsNothing);
      expect(find.byKey(const Key("library-photo-wall")), findsOneWidget);
      expect(catalog.requestedLocationIds, [
        "location-0",
        "location-renamed",
        "location-renamed",
      ]);
      expect(catalog.preferredLocationIds, [
        "location-0",
        "location-renamed",
        "location-renamed",
      ]);
    },
  );
}

Future<void> _revealCurrentViewerFile(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key("viewer-more-menu")));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.byKey(const Key("viewer-open-submenu")));
  await tester.pumpAndSettle();
  await tester.tap(find.text(testChinese.openInExplorer));
  await tester.pumpAndSettle();
}

Future<void> _pumpSynchronizationRefresh(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _verifyTerminalScanFeedbackAcknowledgement(
  WidgetTester tester, {
  required LibraryScanUpdate terminalUpdate,
  required String terminalTitle,
  required bool canRetry,
}) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final initialState = _libraryState(assetCount: 1);
  final catalog = _FailingSynchronizationCatalog();
  final scanner = _HeldLibraryScanner();
  final synchronization = _TestLibrarySynchronization(
    _synchronizationSnapshot(BigInt.two),
  );
  addTearDown(synchronization.dispose);
  addTearDown(scanner.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: applicationTestOverrides([
        initialLibraryStateProvider.overrideWithValue(initialState),
        libraryCatalogProvider.overrideWithValue(catalog),
        libraryScannerProvider.overrideWithValue(scanner),
        librarySynchronizationProvider.overrideWithValue(synchronization),
        libraryUpdateConfiguredRootsProvider.overrideWithValue(
          initialState.roots,
        ),
        libraryUpdatePrimaryBusyProvider.overrideWithValue(false),
      ]),
      child: const AmeApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.text(testChinese.galleryDisplayReloadPending), findsOneWidget);

  final container = ProviderScope.containerOf(
    tester.element(find.byType(AmeApp)),
  );
  container.read(libraryUpdateControllerProvider.notifier).startUpdates(const [
    "root-1",
  ]);
  final scanId = scanner.scanId;
  expect(scanId, isNotNull);
  scanner.add(LibraryScanStarted(scanId: scanId!, rootPath: r"C:\Pictures"));
  scanner.add(terminalUpdate);
  await scanner.close();
  await tester.pump();
  await tester.pump();

  expect(find.text("图库更新"), findsOneWidget);
  expect(find.text(terminalTitle), findsOneWidget);
  expect(
    find.bySemanticsLabel("重试更新 Pictures"),
    canRetry ? findsOneWidget : findsNothing,
  );
  expect(
    find.byKey(const Key("library-update-dismiss-terminal")),
    findsOneWidget,
  );
  expect(find.text(testChinese.galleryDisplayReloadPending), findsNothing);
  expect(scanner.scanCount, 1);

  await tester.tap(find.byKey(const Key("library-update-dismiss-terminal")));
  await tester.pump();

  expect(find.text(terminalTitle), findsNothing);
  expect(find.text(testChinese.galleryDisplayReloadPending), findsOneWidget);
  expect(find.byKey(const Key("notification-primary-action")), findsOneWidget);

  await tester.tap(find.byKey(const Key("notification-primary-action")));
  await _pumpSynchronizationRefresh(tester);

  expect(catalog.loadCount, 2);
  expect(scanner.scanCount, 1);
  expect(find.text(testChinese.galleryDisplayReloadPending), findsOneWidget);
}

LibraryState _libraryState({
  int assetCount = 120,
  String sourceRoot = r"C:\Pictures",
  String? displayRoot,
}) {
  final readableRoot = displayRoot ?? sourceRoot;
  final assets = [
    for (var index = 0; index < assetCount; index++)
      LibraryAsset(
        assetId: "asset-$index",
        locationId: "location-$index",
        rootId: "root-1",
        activeScanId: "scan-1",
        sourceRevision: null,
        sourceGeneration: BigInt.one,
        sourcePath: "$sourceRoot\\$index.jpg",
        displayPath: "$readableRoot\\$index.jpg",
        relativePath: "$index.jpg",
        previewPath: "C:\\Ame\\previews\\$index.jpg",
        fileSize: BigInt.one,
        modifiedUnixMs: index,
        width: 4,
        height: 3,
        previewStatus: LibraryPreviewStatus.ready,
      ),
  ];
  return LibraryState.fromSnapshot(
    LibrarySnapshot(
      catalogPath: "C:\\Ame\\catalog.db",
      revision: BigInt.one,
      queryId: "viewer-position",
      roots: [
        LibraryRoot(
          id: "root-1",
          path: sourceRoot,
          displayPath: readableRoot,
          createdUnixMs: 1,
          assetCount: assets.length,
          issueCount: 0,
          availability: LibraryRootAvailability.available,
        ),
      ],
      assets: assets,
    ),
  );
}

LibraryState _stateWithAssets(LibraryState source, List<LibraryAsset> assets) {
  return LibraryState.fromSnapshot(
    LibrarySnapshot(
      catalogPath: source.catalogPath ?? "",
      revision: source.catalogRevision ?? BigInt.one,
      queryId: source.queryId,
      roots: source.roots,
      assets: assets,
    ),
  );
}

LibraryAsset _assetAtPath(
  LibraryAsset source, {
  String? assetId,
  BigInt? sourceGeneration,
  required String locationId,
  required String relativePath,
}) {
  return LibraryAsset(
    assetId: assetId ?? source.assetId,
    locationId: locationId,
    rootId: source.rootId,
    activeScanId: source.activeScanId,
    sourceRevision: source.sourceRevision,
    sourceGeneration: sourceGeneration ?? source.sourceGeneration,
    sourcePath: "C:\\Pictures\\$relativePath",
    displayPath: "C:\\Pictures\\$relativePath",
    relativePath: relativePath,
    previewPath: source.previewPath,
    fileSize: source.fileSize,
    createdUnixMs: source.createdUnixMs,
    modifiedUnixMs: source.modifiedUnixMs,
    width: source.width,
    height: source.height,
    previewStatus: source.previewStatus,
    previewIssueCode: source.previewIssueCode,
    previewIssueMessage: source.previewIssueMessage,
    metadataEngineId: source.metadataEngineId,
    metadataEngineVersion: source.metadataEngineVersion,
    captureTime: source.captureTime,
    fileIdentity: source.fileIdentity,
  );
}

LibrarySynchronizationSnapshot _synchronizationSnapshot(BigInt revision) {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: revision,
    appliedMutationCount: 1,
    roots: const {},
  );
}

LibrarySynchronizationSnapshot _needsReconciliationSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.needsReconciliation,
        freshnessCause: LibraryCatalogFreshnessCause.changeSourceUnhealthy,
        continuity: LibraryContinuityState.recoveryRequired,
        phase: LibrarySynchronizationPhase.blocked,
        phaseStartedAt: DateTime.utc(2026, 8, 21),
        sourceStatus: LibraryChangeSourceStatus.failed,
        pendingChangeCount: BigInt.from(3),
        retryWaitCount: BigInt.two,
        freshnessUnknownCount: BigInt.one,
        lastIssueCode: "change_source_callback_access_denied",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _automaticRecoverySnapshot({
  BigInt? generation,
}) {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: generation ?? BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.updating,
        freshnessCause: LibraryCatalogFreshnessCause.evidenceGap,
        continuity: LibraryContinuityState.recoveryRequired,
        phase: LibrarySynchronizationPhase.inventoryEnumeration,
        phaseStartedAt: DateTime.utc(2026, 8, 21),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.zero,
        freshnessUnknownCount: BigInt.one,
        lastIssueCode: "change_source_rescan_required",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _firstImportRequiredSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.unknown,
        freshness: LibraryCatalogFreshness.needsReconciliation,
        freshnessCause: LibraryCatalogFreshnessCause.pendingChanges,
        continuity: LibraryContinuityState.baselineRequired,
        phase: LibrarySynchronizationPhase.blocked,
        phaseStartedAt: DateTime.utc(2026, 9, 6),
        sourceStatus: LibraryChangeSourceStatus.stopped,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.zero,
        freshnessUnknownCount: BigInt.zero,
        lastIssueCode: "library_first_import_required",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _legacyRecoveryAuthorityMissingSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.needsReconciliation,
        freshnessCause: LibraryCatalogFreshnessCause.pendingChanges,
        continuity: LibraryContinuityState.recoveryRequired,
        phase: LibrarySynchronizationPhase.blocked,
        phaseStartedAt: DateTime.utc(2026, 8, 21),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.one,
        freshnessUnknownCount: BigInt.one,
        recoveryBlocked: true,
        lastIssueCode: "legacy_recovery_authority_missing",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _explicitRecoveryRequiredSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.needsReconciliation,
        freshnessCause: LibraryCatalogFreshnessCause.evidenceGap,
        continuity: LibraryContinuityState.recoveryRequired,
        phase: LibrarySynchronizationPhase.blocked,
        phaseStartedAt: DateTime.utc(2026, 9, 2),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.one,
        freshnessUnknownCount: BigInt.one,
        recoveryBlocked: true,
        lastIssueCode: "live_gap_v30_explicit_recovery_required",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _persistenceFailureSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.needsReconciliation,
        freshnessCause: LibraryCatalogFreshnessCause.pendingChanges,
        continuity: LibraryContinuityState.recoveryRequired,
        phase: LibrarySynchronizationPhase.blocked,
        phaseStartedAt: DateTime.utc(2026, 8, 21),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.one,
        retryWaitCount: BigInt.one,
        freshnessUnknownCount: BigInt.zero,
        lastIssueCode: "catalog_database_busy",
      ),
    },
  );
}

LibrarySynchronizationSnapshot _synchronizedRootSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.two,
    appliedMutationCount: 1,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.synchronized,
        freshnessCause: LibraryCatalogFreshnessCause.noPendingChanges,
        continuity: LibraryContinuityState.current,
        phase: LibrarySynchronizationPhase.synchronized,
        phaseStartedAt: DateTime.utc(2026, 8, 21),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.zero,
        freshnessUnknownCount: BigInt.zero,
      ),
    },
  );
}

LibrarySynchronizationSnapshot _liveOnlySynchronizedRootSnapshot() {
  return LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.one,
    appliedMutationCount: 0,
    roots: {
      "root-1": LibraryRootSynchronizationStatus(
        rootId: "root-1",
        rootGeneration: BigInt.one,
        availability: LibraryRootAvailability.available,
        freshness: LibraryCatalogFreshness.synchronized,
        freshnessCause: LibraryCatalogFreshnessCause.noPendingChanges,
        continuity: LibraryContinuityState.liveOnly,
        phase: LibrarySynchronizationPhase.synchronized,
        phaseStartedAt: DateTime.utc(2026, 9, 4),
        sourceStatus: LibraryChangeSourceStatus.healthy,
        pendingChangeCount: BigInt.zero,
        retryWaitCount: BigInt.zero,
        freshnessUnknownCount: BigInt.zero,
      ),
    },
  );
}

LibrarySnapshot _snapshotFromState(LibraryState state, {BigInt? revision}) {
  return LibrarySnapshot(
    catalogPath: state.catalogPath ?? "",
    revision: revision ?? state.catalogRevision ?? BigInt.one,
    queryId: state.queryId,
    roots: state.roots,
    assets: state.assets,
  );
}

class _TestLibrarySynchronization implements LibrarySynchronization {
  _TestLibrarySynchronization(this._current);

  final StreamController<LibrarySynchronizationSnapshot> _updates =
      StreamController.broadcast(sync: true);
  LibrarySynchronizationSnapshot _current;

  @override
  LibrarySynchronizationSnapshot get current => _current;

  @override
  Future<LibrarySynchronizationStartResult> start() async =>
      LibrarySynchronizationStartResult.started;

  @override
  Future<void> stop() async {}

  @override
  Stream<LibrarySynchronizationSnapshot> watch() => _updates.stream;

  void publish(LibrarySynchronizationSnapshot snapshot) {
    _current = snapshot;
    _updates.add(snapshot);
  }

  @override
  Future<void> dispose() => _updates.close();
}

class _SynchronizationViewerCatalog
    with LibraryQuerySnapshotFixture
    implements
        LibraryCatalog,
        LibraryStableQueryAnchorCatalog,
        LibraryStableAssetCatalog {
  _SynchronizationViewerCatalog(this.snapshot);

  LibrarySnapshot snapshot;
  final List<String> requestedLocationIds = [];
  final List<String?> preferredLocationIds = [];
  Completer<LibraryAsset?>? _heldAssetLookup;

  @override
  Future<LibrarySnapshot> loadAroundAsset({
    required int maxItems,
    required LibraryGalleryQuery query,
    required String requestedLocationId,
    required String anchorAssetId,
    required int fallbackGlobalItemIndex,
  }) async {
    requestedLocationIds.add(requestedLocationId);
    return snapshot;
  }

  @override
  Future<LibraryAsset?> loadAssetById({
    required String assetId,
    String? preferredLocationId,
  }) async {
    preferredLocationIds.add(preferredLocationId);
    final heldAssetLookup = _heldAssetLookup;
    if (heldAssetLookup != null) {
      return heldAssetLookup.future;
    }
    for (final asset in snapshot.assets) {
      if (asset.assetId == assetId) {
        return asset;
      }
    }
    return null;
  }

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async => snapshot;

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) async => snapshot;

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async {
    return LibraryTimeline(
      revision: snapshot.revision,
      queryId: snapshot.queryId,
      totalItems: snapshot.assets.length,
      buckets: [
        LibraryTimeBucket(
          itemCount: snapshot.assets.length,
          aspectRatioSum: snapshot.assets.length * 4 / 3,
        ),
      ],
    );
  }

  @override
  Future<bool> unregisterRoot(String rootId) async => true;

  void holdNextAssetLookup() {
    _heldAssetLookup = Completer<LibraryAsset?>();
  }

  void completeHeldAssetLookup(LibraryAsset? asset) {
    final heldAssetLookup = _heldAssetLookup;
    _heldAssetLookup = null;
    heldAssetLookup?.complete(asset);
  }
}

class _FailingSynchronizationCatalog
    with LibraryQuerySnapshotFixture
    implements LibraryCatalog {
  int loadCount = 0;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    loadCount += 1;
    throw const LibraryCatalogFailure(
      code: "catalog_unavailable",
      message: "controlled synchronization refresh failure",
    );
  }

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) => throw UnimplementedError();

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async {
    return LibraryTimeline(
      revision: BigInt.one,
      queryId: "viewer-position",
      totalItems: 1,
      buckets: const [LibraryTimeBucket(itemCount: 1, aspectRatioSum: 4 / 3)],
    );
  }

  @override
  Future<bool> unregisterRoot(String rootId) => throw UnimplementedError();
}

class _HeldFailureSynchronizationCatalog
    with LibraryQuerySnapshotFixture
    implements LibraryCatalog {
  _HeldFailureSynchronizationCatalog(this.snapshot);

  final LibrarySnapshot snapshot;
  final Completer<void> _heldLoad = Completer<void>();
  int loadCount = 0;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    loadCount += 1;
    if (loadCount == 1) {
      await _heldLoad.future;
      throw const LibraryCatalogFailure(
        code: "catalog_unavailable",
        message: "controlled in-flight synchronization failure",
      );
    }
    return snapshot;
  }

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) async => snapshot;

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async =>
      _timelineFromSnapshot(snapshot);

  @override
  Future<bool> unregisterRoot(String rootId) async => true;

  void failHeldLoad() => _heldLoad.complete();
}

class _FailOnceSynchronizationCatalog
    with LibraryQuerySnapshotFixture
    implements LibraryCatalog {
  _FailOnceSynchronizationCatalog(this.snapshot);

  final LibrarySnapshot snapshot;
  int loadCount = 0;

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    loadCount += 1;
    if (loadCount == 1) {
      throw const LibraryCatalogFailure(
        code: "catalog_unavailable",
        message: "controlled synchronization refresh failure",
      );
    }
    return snapshot;
  }

  @override
  Future<LibrarySnapshot> loadAtTime({
    required int maxItems,
    required LibraryGalleryQuery query,
    required LibraryTimeAnchor anchor,
  }) async => snapshot;

  @override
  Future<LibraryTimeline> loadTimeline(LibraryGalleryQuery query) async =>
      _timelineFromSnapshot(snapshot);

  @override
  Future<bool> unregisterRoot(String rootId) async => true;
}

class _HeldLibraryScanner implements LibraryScanner {
  @override
  Future<void> cancelRetainedScan(String scanId) async {
    throw StateError("This fixture has no retained cancellation command");
  }

  final StreamController<LibraryScanUpdate> _updates =
      StreamController.broadcast(sync: true);
  String? scanId;
  int scanCount = 0;

  @override
  bool cancel(String scanId) => true;

  @override
  Future<RecoverableLibraryScan?> loadPausedScan() async => null;

  @override
  Future<RecoverableLibraryScan?> loadRecoverableScan() async => null;

  @override
  bool pause(String scanId) => true;

  @override
  bool suspend(String scanId) => true;

  @override
  Stream<LibraryScanUpdate> scan({
    required String scanId,
    required String rootPath,
    required int? itemLimit,
    required int? entryLimit,
    required int previewEdge,
  }) {
    scanCount += 1;
    this.scanId = scanId;
    return _updates.stream;
  }

  @override
  Stream<LibraryScanUpdate> resume({
    required String scanId,
    required String rootPath,
    required int? itemLimit,
    required int? entryLimit,
    required int previewEdge,
  }) {
    scanCount += 1;
    this.scanId = scanId;
    return _updates.stream;
  }

  void add(LibraryScanUpdate update) => _updates.add(update);

  Future<void> close() => _updates.close();

  Future<void> dispose() async {
    if (!_updates.isClosed) {
      await _updates.close();
    }
  }
}

class _FailingDirectoryPicker implements DirectoryPicker {
  const _FailingDirectoryPicker();

  @override
  Future<String?> pickDirectory() {
    throw StateError("controlled picker failure");
  }
}

LibraryTimeline _timelineFromSnapshot(LibrarySnapshot snapshot) {
  return LibraryTimeline(
    revision: snapshot.revision,
    queryId: snapshot.queryId,
    totalItems: snapshot.assets.length,
    buckets: [
      LibraryTimeBucket(
        itemCount: snapshot.assets.length,
        aspectRatioSum: snapshot.assets.length * 4 / 3,
      ),
    ],
  );
}

class _RecordingPlatformActions implements LibraryPlatformActions {
  final List<String> revealedFiles = [];
  final List<String> filesOpenedWithDefaultApplication = [];
  final List<String> filesOpenedWithChosenApplication = [];

  @override
  Future<void> openFileWithDefaultApplication(String path) async {
    filesOpenedWithDefaultApplication.add(path);
  }

  @override
  Future<void> chooseApplicationForFile(String path) async {
    filesOpenedWithChosenApplication.add(path);
  }

  @override
  Future<void> copyText(String value) async {}

  @override
  Future<void> revealDirectory(String path) async {}

  @override
  Future<void> revealFile(String path) async {
    revealedFiles.add(path);
  }

  @override
  Future<void> revealLibraryFolder(
    String rootPath,
    String relativePath,
  ) async {}
}
