import "package:cedarflake_ame/app/messages/ame_message.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/app/presentation/ame_selection_checkbox.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_synchronization_models.dart";
import "package:cedarflake_ame/features/library/presentation/library_synchronization_notifications.dart";
import "package:cedarflake_ame/features/library/presentation/pages/unified_library_screen.dart";
import "package:cedarflake_ame/features/settings/application/ame_preferences.dart";
import "package:cedarflake_ame/features/settings/domain/ame_preferences.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<void> verifyDesktopLanguageWorkflow(WidgetTester tester) async {
  final screen = find.byType(UnifiedLibraryScreen);
  final container = ProviderScope.containerOf(tester.element(screen));
  final initial = container.read(libraryControllerProvider);
  final asset = initial.assets.first;
  final root = initial.roots.firstWhere((root) => root.id == asset.rootId);
  final notifications = container.read(
    ameNotificationControllerProvider.notifier,
  );
  final condition = LibraryRootSynchronizationStatus(
    rootId: root.id,
    rootGeneration: BigInt.one,
    availability: LibraryRootAvailability.available,
    freshness: LibraryCatalogFreshness.needsReconciliation,
    freshnessCause: LibraryCatalogFreshnessCause.evidenceGap,
    continuity: LibraryContinuityState.recoveryRequired,
    phase: LibrarySynchronizationPhase.blocked,
    phaseStartedAt: DateTime.now(),
    sourceStatus: LibraryChangeSourceStatus.healthy,
    pendingChangeCount: BigInt.one,
    retryWaitCount: BigInt.zero,
    freshnessUnknownCount: BigInt.zero,
    recoveryBlocked: true,
    lastIssueCode: "live_gap_v30_explicit_recovery_required",
  );
  LibrarySynchronizationNotifications(
    notifications: notifications,
    readRoots: () => initial.roots,
  ).accept(
    LibrarySynchronizationSnapshot(
      isRunning: true,
      catalogRevision: initial.catalogRevision!,
      appliedMutationCount: 0,
      roots: {root.id: condition},
    ),
  );
  final observed = container
      .read(ameNotificationControllerProvider)
      .history
      .first;
  expect(observed.sourcePath, root.displayPath);
  final folder =
      (observed.title as AmeSynchronizationBlockedFolderMessage).name;
  expect(root.displayPath, contains(folder));
  notifications.dismiss(observed.id);
  await tester.pumpAndSettle();
  final checkbox = find.byKey(ValueKey("select-${asset.locationId}"));
  await tester.tap(find.byKey(const Key("library-select-button")));
  await tester.pumpAndSettle();
  await tester.tap(checkbox);
  await tester.pumpAndSettle();
  expect(tester.widget<AmeSelectionCheckbox>(checkbox).value, isTrue);

  Future<AppLocalizations> chooseLanguage(
    AmeLanguagePreference language,
    Locale locale,
  ) async {
    await tester.tap(find.byKey(const Key("library-sidebar-settings")));
    await tester.pumpAndSettle();
    final choice = find.byKey(const Key("ame-language-choice"));
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey("ame-choice-option-$language")));
    await tester.pumpAndSettle();
    expect(container.read(amePreferencesControllerProvider).language, language);
    expect(Localizations.localeOf(tester.element(screen)), locale);
    final strings = await AppLocalizations.delegate.load(locale);
    expect(find.text(strings.settingsLanguage), findsOneWidget);
    expect(
      (await container.read(amePreferenceStoreProvider).loadAmePreferences())
          .language,
      language,
    );
    return strings;
  }

  await chooseLanguage(AmeLanguagePreference.en, ameEnglishLocale);
  await chooseLanguage(AmeLanguagePreference.zhHans, ameChineseLocale);
  await tester.tap(
    find.byKey(const Key("workbench-gallery")).hitTestable().first,
  );
  await tester.pumpAndSettle();
  expect(tester.widget<AmeSelectionCheckbox>(checkbox).value, isTrue);

  for (final (preference, locale) in const [
    (AmeLanguagePreference.en, ameEnglishLocale),
    (AmeLanguagePreference.ja, ameJapaneseLocale),
  ]) {
    final strings = await chooseLanguage(preference, locale);
    await tester.tap(
      find.byKey(const Key("workbench-gallery")).hitTestable().first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<AmeSelectionCheckbox>(checkbox).value, isTrue);
    expect(
      container.read(libraryControllerProvider).assets.first.displayPath,
      asset.displayPath,
    );
    await tester.tap(find.byKey(const Key("notification-history-button")));
    await tester.pumpAndSettle();
    final row = find.byKey(Key("notification-history-item-${observed.id}"));
    expect(
      find.descendant(
        of: row,
        matching: find.text(strings.synchronizationBlockedFolder(folder)),
      ),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    final detail = find.byType(AlertDialog);
    expect(
      find.descendant(of: detail, matching: find.text(root.displayPath)),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: detail, matching: find.text(strings.updateLibrary)),
    );
    await tester.pumpAndSettle();
    final update = find.byKey(const Key("library-update-dialog"));
    final selectedFolder = find.descendant(
      of: update,
      matching: find.byKey(ValueKey("library-update-root-${root.id}")),
    );
    expect(tester.widget<CheckboxListTile>(selectedFolder).value, isTrue);
    await tester.tap(
      find.descendant(of: update, matching: find.text(strings.cancel)),
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key("library-cancel-selection")));
  await tester.pumpAndSettle();
  await chooseLanguage(AmeLanguagePreference.zhHans, ameChineseLocale);
  await tester.tap(
    find.byKey(const Key("workbench-gallery")).hitTestable().first,
  );
  await tester.pumpAndSettle();
  notifications.resolve(observed.dedupeKey!);
}
