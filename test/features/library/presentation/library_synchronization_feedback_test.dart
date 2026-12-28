import "dart:async";

import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/messages/ame_message.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/library_synchronization.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:cedarflake_ame/features/library/domain/library_synchronization_models.dart";
import "package:cedarflake_ame/features/library/presentation/library_synchronization_feedback.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/inert_library_synchronization.dart";
import "../../../support/localized_test_app.dart";
import "../support/concurrent_library_scanner.dart";
import "../../../support/application_test_bindings.dart";

void main() {
  test(
    "background verification keeps status without announcing synchronization",
    () {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(
          recoveryBlocked: false,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.backgroundVerification,
          continuity: LibraryContinuityState.recoveryRequired,
          retryCount: 0,
        ),
      );
      expect(
        feedback.sourceLabel.resolve(testChinese),
        testChinese.backgroundVerification,
      );
      expect(feedback.shouldNotify, isFalse);
      expect(feedback.requiresManualLibraryUpdate, isFalse);
      final blocked = LibrarySynchronizationFeedback.fromStatus(
        _status(phase: LibrarySynchronizationPhase.backgroundVerification),
      );
      expect(blocked.shouldNotify, isTrue);
      expect(
        blocked.sourceLabel.resolve(testChinese),
        testChinese.needsReconciliation,
      );
    },
  );

  test("a notification without a loaded folder name uses a readable title", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(_status());
    expect(feedback.titleForRoot(null).resolve(testChinese), "图库更新受阻");
    expect(
      feedback.titleForRoot("Pictures").resolve(testChinese),
      "“Pictures”更新受阻",
    );
  });

  test("active baseline is progress rather than an unresolved fault", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(
        recoveryBlocked: false,
        issueCode: null,
        freshness: LibraryCatalogFreshness.updating,
        phase: LibrarySynchronizationPhase.inventoryEnumeration,
        continuity: LibraryContinuityState.baselineRequired,
        retryCount: 0,
      ),
    );
    expect(feedback.message.resolve(testChinese), "正在检查目录");
    expect(feedback.severity, AmeNotificationSeverity.info);
    expect(feedback.detail, isNull);
    expect(feedback.requiresManualLibraryUpdate, isFalse);
    expect(feedback.shouldNotify, isFalse);
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.synchronizing,
    );
    expect(
      feedback.titleForRoot("Pictures").resolve(testChinese),
      "“Pictures”正在更新",
    );
  });

  test("unresolved evidence does not claim recovery is already running", () {
    for (final issue in [
      null,
      "library_reconciliation_failed",
      "catalog_database_busy",
      "change_source_event_incomplete",
      "change_source_watch_failed",
    ]) {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(recoveryBlocked: false, issueCode: issue, retryCount: 0),
      );
      expect(feedback.message.resolve(testChinese), isNot(contains("正在自动")));
      expect(feedback.message.resolve(testChinese), isNot(contains("将自动重试")));
      expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
    }
  });

  test("exhausted directory work does not promise another scheduled retry", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(_status());

    expect(
      feedback.message.resolve(testChinese),
      testChinese.synchronizationRecoveryBlocked,
    );
    expect(feedback.detail?.resolve(testChinese), contains("1 项更新尚未完成"));
    expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
    expect(feedback.requiresManualLibraryUpdate, isFalse);
    expect(feedback.severity, AmeNotificationSeverity.warning);
  });

  test("blocked work explains its cause without admitting a manual scan", () {
    final cases = <String?, AmeLabel>{
      null: AmeLabel.synchronizationRecoveryBlocked,
      "unknown_directory_failure": AmeLabel.synchronizationRecoveryBlocked,
      "change_source_callback_capacity_exceeded":
          AmeLabel.synchronizationCapacityExceeded,
      "change_source_watch_failed": AmeLabel.synchronizationSourceUnhealthy,
      "authoritative_recovery_failed": AmeLabel.synchronizationRecoveryFailed,
      "library_reconciliation_failed": AmeLabel.synchronizationRecoveryFailed,
      "metadata_inventory_root_identity_changed":
          AmeLabel.synchronizationSourceChanged,
      "root_identity_changed": AmeLabel.synchronizationSourceChanged,
      "root_unavailable": AmeLabel.synchronizationSourceMissing,
      "change_source_root_unavailable": AmeLabel.synchronizationSourceMissing,
      "change_source_watch_access_denied":
          AmeLabel.synchronizationMonitoringAccessDenied,
      "root_identity_unavailable": AmeLabel.synchronizationSourceUnavailable,
    };
    for (final entry in cases.entries) {
      for (final cause in LibraryCatalogFreshnessCause.values) {
        final feedback = LibrarySynchronizationFeedback.fromStatus(
          _status(issueCode: entry.key, cause: cause),
        );
        expect(feedback.message, entry.value, reason: "${entry.key} / $cause");
        expect(feedback.shouldNotify, isTrue);
        expect(feedback.requiresManualLibraryUpdate, isFalse);
      }
    }
  });

  test(
    "exhausted persistence errors retain severity without scan admission",
    () {
      for (final issue in [
        "catalog_database_busy",
        "change_queue_write_failed",
        "database_unavailable",
      ]) {
        final feedback = LibrarySynchronizationFeedback.fromStatus(
          _status(issueCode: issue),
        );
        expect(
          feedback.message.resolve(testChinese),
          testChinese.synchronizationPersistenceFailed,
        );
        expect(feedback.severity, AmeNotificationSeverity.error);
        expect(feedback.requiresManualLibraryUpdate, isFalse);
      }
    },
  );

  test("eligible automatic retry is quiet progress with a past failure", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(
        recoveryBlocked: false,
        freshness: LibraryCatalogFreshness.updating,
        phase: LibrarySynchronizationPhase.retryWait,
        issueCode: "library_reconciliation_failed",
      ),
    );
    expect(
      feedback.message.resolve(testChinese),
      testChinese.synchronizationAutomaticRetry,
    );
    expect(feedback.detail?.resolve(testChinese), contains("1 项等待重试"));
    expect(feedback.requiresManualLibraryUpdate, isFalse);
    expect(feedback.shouldNotify, isFalse);
    expect(feedback.severity, AmeNotificationSeverity.info);
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.synchronizationRetryPending,
    );
  });

  test("updating freshness cannot hide a blocked or failed operation", () {
    for (final phase in [
      LibrarySynchronizationPhase.inventoryEnumeration,
      LibrarySynchronizationPhase.retryWait,
      LibrarySynchronizationPhase.queuePublication,
    ]) {
      for (final source in [
        LibraryChangeSourceStatus.healthy,
        LibraryChangeSourceStatus.failed,
      ]) {
        final feedback = LibrarySynchronizationFeedback.fromStatus(
          _status(
            freshness: LibraryCatalogFreshness.updating,
            phase: phase,
            sourceStatus: source,
          ),
        );
        expect(feedback.shouldNotify, isTrue);
        expect(
          feedback.sourceLabel.resolve(testChinese),
          testChinese.needsReconciliation,
        );
        expect(
          feedback.titleForRoot("Pictures").resolve(testChinese),
          "“Pictures”更新受阻",
        );
        expect(feedback.detail?.resolve(testChinese), "1 项更新尚未完成");
        expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
        expect(feedback.message.resolve(testChinese), isNot(contains("正在")));
        expect(feedback.severity, isNot(AmeNotificationSeverity.info));
      }
    }
  });

  test(
    "failed monitor remains visible during an unrelated automatic attempt",
    () {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.inventoryEnumeration,
          recoveryBlocked: false,
          sourceStatus: LibraryChangeSourceStatus.failed,
          issueCode: "change_source_watch_failed",
        ),
      );
      expect(feedback.shouldNotify, isTrue);
      expect(
        feedback.sourceLabel.resolve(testChinese),
        testChinese.needsReconciliation,
      );
      expect(feedback.severity, AmeNotificationSeverity.error);
      expect(
        feedback.message.resolve(testChinese),
        testChinese.synchronizationSourceUnhealthy,
      );
      expect(feedback.detail?.resolve(testChinese), "1 项更新尚未完成");
      expect(feedback.detail?.resolve(testChinese), isNot(contains("正在核对")));
    },
  );

  test("unconfirmed evidence names no failure or scheduled recovery", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(recoveryBlocked: false, issueCode: null),
    );
    expect(feedback.shouldNotify, isFalse);
    expect(feedback.severity, AmeNotificationSeverity.info);
    expect(
      feedback.titleForRoot("Pictures").resolve(testChinese),
      "“Pictures”图库尚未核对",
    );
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.synchronizationUnconfirmed,
    );
    expect(feedback.detail?.resolve(testChinese), "1 项更新尚未完成 · 还有文件变化待检查");
    expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
    expect(feedback.requiresManualLibraryUpdate, isFalse);
  });

  test("a retry phase without deferred work does not promise a retry", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(
        recoveryBlocked: false,
        issueCode: null,
        freshness: LibraryCatalogFreshness.updating,
        phase: LibrarySynchronizationPhase.retryWait,
        retryCount: 0,
      ),
    );
    expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
    expect(feedback.message.resolve(testChinese), isNot(contains("等待重试")));
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.synchronizationUnconfirmed,
    );
  });

  test(
    "healthy active recovery does not turn historical issues into faults",
    () {
      for (final issue in [
        "catalog_database_busy",
        "change_source_rescan_required",
      ]) {
        final feedback = LibrarySynchronizationFeedback.fromStatus(
          _status(
            recoveryBlocked: false,
            issueCode: issue,
            freshness: LibraryCatalogFreshness.updating,
            phase: LibrarySynchronizationPhase.inventoryEnumeration,
          ),
        );
        expect(feedback.shouldNotify, isFalse);
        expect(
          feedback.sourceLabel.resolve(testChinese),
          testChinese.synchronizing,
        );
        expect(
          feedback.message.resolve(testChinese),
          testChinese.synchronizationCheckingFolder,
        );
        expect(feedback.severity, AmeNotificationSeverity.info);
      }
    },
  );

  test("synchronized text requires continuity and no unresolved work", () {
    for (final continuity in [
      LibraryContinuityState.current,
      LibraryContinuityState.liveOnly,
      LibraryContinuityState.catchingUp,
    ]) {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(
          recoveryBlocked: false,
          issueCode: null,
          freshness: LibraryCatalogFreshness.synchronized,
          phase: LibrarySynchronizationPhase.synchronized,
          continuity: continuity,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      if (continuity == LibraryContinuityState.catchingUp) {
        expect(
          feedback.sourceLabel.resolve(testChinese),
          testChinese.synchronizationUnconfirmed,
        );
        expect(
          feedback.message.resolve(testChinese),
          isNot(testChinese.synchronizationCompleted),
        );
      } else if (continuity == LibraryContinuityState.liveOnly) {
        expect(feedback.shouldNotify, isFalse);
        expect(
          feedback.sourceLabel.resolve(testChinese),
          testChinese.continuityLiveOnly,
        );
        expect(
          feedback.message.resolve(testChinese),
          testChinese.manualUpdateDetail,
        );
        expect(feedback.detail, isNull);
      } else {
        expect(feedback.shouldNotify, isFalse);
        expect(
          feedback.message.resolve(testChinese),
          testChinese.synchronizationCompleted,
        );
      }
    }
    final unresolved = LibrarySynchronizationFeedback.fromStatus(
      _status(
        recoveryBlocked: false,
        issueCode: null,
        freshness: LibraryCatalogFreshness.synchronized,
        phase: LibrarySynchronizationPhase.synchronized,
        continuity: LibraryContinuityState.current,
        retryCount: 0,
      ),
    );
    expect(
      unresolved.sourceLabel.resolve(testChinese),
      testChinese.synchronizationUnconfirmed,
    );
  });

  test(
    "completed automatic verification remains synchronized without journal continuity",
    () {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(
          issueCode: "persistent_journal_metadata_fallback",
          recoveryBlocked: false,
          freshness: LibraryCatalogFreshness.synchronized,
          phase: LibrarySynchronizationPhase.synchronized,
          continuity: LibraryContinuityState.liveOnly,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      expect(
        feedback.sourceLabel.resolve(testChinese),
        testChinese.synchronized,
      );
      expect(
        feedback.message.resolve(testChinese),
        testChinese.synchronizationCompleted,
      );
      expect(feedback.shouldNotify, isFalse);
    },
  );

  test("blocked phase alone does not invent exhausted recovery authority", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(recoveryBlocked: false, issueCode: "catalog_database_busy"),
    );
    expect(
      feedback.message.resolve(testChinese),
      testChinese.synchronizationPersistenceFailed,
    );
    expect(feedback.requiresManualLibraryUpdate, isFalse);
    expect(feedback.severity, AmeNotificationSeverity.error);
  });

  test("historical recovery failures cannot override current progress", () {
    for (final issue in [
      "legacy_recovery_authority_missing",
      "live_gap_v30_explicit_recovery_required",
      "metadata_inventory_root_identity_changed",
      "root_unavailable",
    ]) {
      final progress = LibrarySynchronizationFeedback.fromStatus(
        _status(
          issueCode: issue,
          recoveryBlocked: false,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.inventoryComparison,
        ),
      );
      expect(
        progress.sourceLabel.resolve(testChinese),
        testChinese.synchronizing,
      );
      expect(
        progress.message.resolve(testChinese),
        testChinese.synchronizationCheckingChanges,
      );
      expect(progress.shouldNotify, isFalse);
      expect(progress.requiresManualLibraryUpdate, isFalse);

      final completed = LibrarySynchronizationFeedback.fromStatus(
        _status(
          issueCode: issue,
          recoveryBlocked: false,
          freshness: LibraryCatalogFreshness.synchronized,
          phase: LibrarySynchronizationPhase.synchronized,
          continuity: LibraryContinuityState.current,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      expect(
        completed.sourceLabel.resolve(testChinese),
        testChinese.synchronized,
      );
      expect(
        completed.message.resolve(testChinese),
        testChinese.synchronizationCompleted,
      );
      expect(completed.shouldNotify, isFalse);
      expect(completed.requiresManualLibraryUpdate, isFalse);
    }
  });

  test("unavailable roots do not expose obsolete manual recovery actions", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(
        availability: LibraryRootAvailability.offline,
        issueCode: "legacy_recovery_authority_missing",
      ),
    );
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.sourceUnavailable,
    );
    expect(
      feedback.message.resolve(testChinese),
      testChinese.synchronizationSourceUnavailable,
    );
    expect(feedback.detail?.resolve(testChinese), "1 项更新尚未完成");
    expect(feedback.requiresManualLibraryUpdate, isFalse);
    expect(feedback.detail?.resolve(testChinese), isNot(contains("等待重试")));
  });

  test("unavailable phase cannot claim automatic processing", () {
    final feedback = LibrarySynchronizationFeedback.fromStatus(
      _status(
        recoveryBlocked: false,
        issueCode: null,
        freshness: LibraryCatalogFreshness.updating,
        phase: LibrarySynchronizationPhase.unavailable,
      ),
    );
    expect(
      feedback.sourceLabel.resolve(testChinese),
      testChinese.synchronizationUnconfirmed,
    );
    expect(
      feedback.message.resolve(testChinese),
      testChinese.synchronizationEvidenceGap,
    );
    expect(feedback.shouldNotify, isFalse);
  });

  test(
    "dormant first import leaves guidance in the gallery and task panel",
    () {
      final feedback = LibrarySynchronizationFeedback.fromStatus(
        _status(
          issueCode: "library_first_import_required",
          recoveryBlocked: false,
          continuity: LibraryContinuityState.baselineRequired,
          sourceStatus: LibraryChangeSourceStatus.stopped,
          retryCount: 0,
        ),
      );
      expect(
        feedback.message.resolve(testChinese),
        testChinese.firstImportIncomplete,
      );
      expect(feedback.detail, isNull);
      expect(feedback.shouldNotify, isFalse);
      expect(feedback.severity, AmeNotificationSeverity.info);
      expect(feedback.requiresManualLibraryUpdate, isFalse);
    },
  );

  test(
    "legacy and explicit manual recovery preserve their distinct contracts",
    () {
      final legacy = LibrarySynchronizationFeedback.fromStatus(
        _status(issueCode: "legacy_recovery_authority_missing"),
      );
      expect(
        legacy.message.resolve(testChinese),
        testChinese.synchronizationLegacyRecoveryAuthorityMissing,
      );
      expect(legacy.requiresManualLibraryUpdate, isTrue);

      final explicit = LibrarySynchronizationFeedback.fromStatus(
        _status(issueCode: "live_gap_v30_explicit_recovery_required"),
      );
      expect(
        explicit.message.resolve(testChinese),
        testChinese.synchronizationLegacyRecoveryAuthorityMissing,
      );
      expect(explicit.requiresManualLibraryUpdate, isTrue);

      final unblocked = LibrarySynchronizationFeedback.fromStatus(
        _status(
          issueCode: "live_gap_v30_explicit_recovery_required",
          recoveryBlocked: false,
        ),
      );
      expect(unblocked.requiresManualLibraryUpdate, isFalse);
    },
  );

  testWidgets(
    "sidebar waits for the startup journal check before showing synchronized",
    (tester) async {
      final synchronization = _FeedbackSynchronization(
        _status(
          issueCode: null,
          recoveryBlocked: false,
          cause: LibraryCatalogFreshnessCause.pendingChanges,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.reconciliation,
          continuity: LibraryContinuityState.catchingUp,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      final scanner = ConcurrentLibraryScanner();
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);
      await _pumpSource(tester, synchronization, scanner);
      expect(find.text(testChinese.synchronizing), findsOneWidget);
      expect(find.text(testChinese.synchronized), findsNothing);

      synchronization.publish(
        _status(
          issueCode: null,
          recoveryBlocked: false,
          cause: LibraryCatalogFreshnessCause.noPendingChanges,
          freshness: LibraryCatalogFreshness.synchronized,
          phase: LibrarySynchronizationPhase.synchronized,
          continuity: LibraryContinuityState.current,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(testChinese.synchronized), findsOneWidget);
      expect(find.text(testChinese.synchronizing), findsNothing);
      expect(scanner.startedRootPaths, isEmpty);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
      final catalog =
          container.read(libraryControllerProvider.notifier) as _SourceLibrary;
      catalog.publishPeer();
      await tester.pumpAndSettle();
      expect(find.text(testChinese.synchronized), findsOneWidget);
      expect(find.text(testChinese.synchronizationUnconfirmed), findsOneWidget);
      catalog.relocateOriginal();
      await tester.pumpAndSettle();
      expect(find.text(testChinese.synchronized), findsNothing);
      expect(
        find.text(testChinese.synchronizationUnconfirmed),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    "retained blocked feedback explains recovery without starting a scan",
    (tester) async {
      final synchronization = _FeedbackSynchronization(
        _status(recoveryBlocked: false, issueCode: null, retryCount: 0),
      );
      final scanner = ConcurrentLibraryScanner();
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);

      await _pumpSource(tester, synchronization, scanner);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      expect(
        container.read(ameNotificationControllerProvider).history,
        isEmpty,
      );
      expect(find.text(testChinese.synchronizationUnconfirmed), findsOneWidget);
      synchronization.publish(_status());
      await tester.pump();
      expect(
        container.read(ameNotificationControllerProvider).history,
        hasLength(1),
      );
      await tester.pump();

      expect(
        find.text(testChinese.synchronizationRecoveryBlocked),
        findsOneWidget,
      );
      expect(find.text(testChinese.synchronizationEvidenceGap), findsNothing);
      expect(find.textContaining("1 项更新尚未完成"), findsOneWidget);
      expect(find.textContaining("1 项等待重试"), findsNothing);
      expect(
        find.byKey(const Key("notification-primary-action")),
        findsNothing,
      );
      expect(scanner.startedRootPaths, isEmpty);

      synchronization.publish(_status(issueCode: "catalog_database_busy"));
      await tester.pump();
      final history = container.read(ameNotificationControllerProvider).history;
      expect(history, hasLength(1));
      expect(
        history.single.message.resolve(testChinese),
        testChinese.synchronizationPersistenceFailed,
      );
      expect(history.single.technicalCode, "catalog_database_busy");
      expect(history.single.severity, AmeNotificationSeverity.error);
      expect(history.single.actionId, isNull);
      expect(scanner.startedRootPaths, isEmpty);

      synchronization.publish(
        _status(
          recoveryBlocked: true,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.retryWait,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text("“Generated”更新受阻"), findsOneWidget);
      expect(find.text(testChinese.synchronizationRetryPending), findsNothing);
      expect(
        find.text(testChinese.synchronizationCheckingFolder),
        findsNothing,
      );

      synchronization.publish(
        _status(
          recoveryBlocked: false,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.retryWait,
          issueCode: "library_reconciliation_failed",
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("“Generated”更新受阻"), findsNothing);
      expect(
        find.text(testChinese.synchronizationRetryPending),
        findsOneWidget,
      );
      expect(
        container
            .read(ameNotificationControllerProvider)
            .history
            .single
            .isActive,
        isFalse,
      );
      expect(scanner.startedRootPaths, isEmpty);

      synchronization.publish(
        _status(
          recoveryBlocked: false,
          issueCode: null,
          freshness: LibraryCatalogFreshness.updating,
          phase: LibrarySynchronizationPhase.inventoryEnumeration,
          continuity: LibraryContinuityState.baselineRequired,
          retryCount: 0,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text(testChinese.synchronizationRecoveryBlocked),
        findsNothing,
      );
      expect(find.textContaining("更新受阻"), findsNothing);
      expect(find.text(testChinese.synchronizing), findsOneWidget);
      expect(find.text(testChinese.synchronized), findsNothing);
      expect(scanner.startedRootPaths, isEmpty);

      synchronization.publish(
        _status(
          recoveryBlocked: false,
          issueCode: null,
          freshness: LibraryCatalogFreshness.synchronized,
          phase: LibrarySynchronizationPhase.synchronized,
          continuity: LibraryContinuityState.current,
          retryCount: 0,
          unknownCount: 0,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(testChinese.synchronized), findsOneWidget);
      expect(find.text(testChinese.synchronizing), findsNothing);
      expect(
        container.read(ameNotificationControllerProvider).history,
        hasLength(1),
      );
      expect(scanner.startedRootPaths, isEmpty);
    },
  );

  testWidgets(
    "a reconnected folder can be updated without reloading the catalog",
    (tester) async {
      final offline = _status(
        availability: LibraryRootAvailability.offline,
        freshness: LibraryCatalogFreshness.unavailable,
        cause: LibraryCatalogFreshnessCause.rootUnavailable,
        phase: LibrarySynchronizationPhase.unavailable,
        continuity: LibraryContinuityState.unavailable,
        sourceStatus: LibraryChangeSourceStatus.stopped,
        issueCode: null,
        recoveryBlocked: false,
        retryCount: 0,
        unknownCount: 0,
      );
      final online = _status(
        freshness: LibraryCatalogFreshness.synchronized,
        cause: LibraryCatalogFreshnessCause.noPendingChanges,
        phase: LibrarySynchronizationPhase.synchronized,
        continuity: LibraryContinuityState.current,
        issueCode: null,
        recoveryBlocked: false,
        retryCount: 0,
        unknownCount: 0,
      );
      final synchronization = _FeedbackSynchronization(offline);
      final scanner = ConcurrentLibraryScanner();
      addTearDown(synchronization.dispose);
      addTearDown(scanner.dispose);
      await _pumpSource(
        tester,
        synchronization,
        scanner,
        initial: LibraryRootAvailability.offline,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AmeApp)),
      );
      final before = container.read(libraryControllerProvider);
      expect(find.text(testChinese.sourceOffline), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey("source-more-root-1")));
      await tester.pumpAndSettle();
      await tester.tap(find.text(testChinese.updateLibrary));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey("library-update-root-root-1"));
      final confirm = find.byKey(const Key("library-update-confirm"));
      expect(tester.widget<CheckboxListTile>(row).enabled, isFalse);

      synchronization.publish(online, revision: 0);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(row).enabled, isFalse);
      expect(find.text(testChinese.sourceOffline), findsOneWidget);

      synchronization.publish(online);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(row).enabled, isTrue);
      expect(find.text(testChinese.synchronized), findsOneWidget);
      expect(find.text(testChinese.sourceOffline), findsNothing);
      await tester.tap(row);
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);

      synchronization.publish(offline);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(row).enabled, isFalse);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(scanner.startedRootPaths, isEmpty);

      synchronization.publish(online);
      await tester.pumpAndSettle();
      expect(container.read(libraryControllerProvider), same(before));
      expect(tester.widget<CheckboxListTile>(row).value, isFalse);
      await tester.tap(row);
      await tester.pump();
      await tester.tap(confirm);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(scanner.startedRootPaths, [r"C:\Generated"]);

      final scan = scanner.activeScanIds.single;
      scanner.add(
        scan,
        const LibraryScanFailed(code: "scan_failed", message: "failed"),
      );
      await scanner.close(scan);
      await tester.pumpAndSettle();
      final retry = find.bySemanticsLabel(testChinese.retryRoot("Generated"));
      expect(retry, findsOneWidget);
      synchronization.publish(offline);
      await tester.pumpAndSettle();
      expect(retry, findsNothing);
      expect(
        find.bySemanticsLabel(testChinese.closeRootUpdate("Generated")),
        findsOneWidget,
      );
      synchronization.publish(online);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pump();
      expect(scanner.startedRootPaths, [r"C:\Generated", r"C:\Generated"]);
    },
  );
}

Future<void> _pumpSource(
  WidgetTester tester,
  _FeedbackSynchronization synchronization,
  ConcurrentLibraryScanner scanner, {
  LibraryRootAvailability initial = LibraryRootAvailability.available,
}) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: applicationTestOverrides([
        libraryControllerProvider.overrideWith(_SourceLibrary.new),
        initialLibraryStateProvider.overrideWithValue(
          LibraryState(
            status: LibraryStatus.completed,
            catalogRevision: BigInt.one,
            roots: [_source("root-1", r"C:\Generated", initial)],
          ),
        ),
        libraryScannerProvider.overrideWithValue(scanner),
        librarySynchronizationProvider.overrideWithValue(synchronization),
      ]),
      child: const AmeApp(),
    ),
  );
  await tester.pump();
}

class _SourceLibrary extends LibraryController {
  void publishPeer() {
    state = state.copyWith(
      catalogRevision: BigInt.two,
      roots: [...state.roots, _source("root-2", r"D:\Peer")],
    );
  }

  void relocateOriginal() {
    state = state.copyWith(
      catalogRevision: BigInt.from(3),
      roots: [_source("root-1", r"D:\Moved"), state.roots.last],
    );
  }
}

LibraryRoot _source(
  String id,
  String path, [
  LibraryRootAvailability availability = LibraryRootAvailability.available,
]) => LibraryRoot(
  id: id,
  path: path,
  displayPath: path,
  createdUnixMs: 1,
  assetCount: 0,
  issueCount: 0,
  availability: availability,
);

LibraryRootSynchronizationStatus _status({
  LibraryRootAvailability availability = LibraryRootAvailability.available,
  String? issueCode = "directory_unreadable",
  bool recoveryBlocked = true,
  LibraryCatalogFreshnessCause cause = LibraryCatalogFreshnessCause.evidenceGap,
  LibraryCatalogFreshness freshness =
      LibraryCatalogFreshness.needsReconciliation,
  LibrarySynchronizationPhase phase = LibrarySynchronizationPhase.blocked,
  LibraryContinuityState continuity = LibraryContinuityState.recoveryRequired,
  LibraryChangeSourceStatus sourceStatus = LibraryChangeSourceStatus.healthy,
  int retryCount = 1,
  int unknownCount = 1,
}) => LibraryRootSynchronizationStatus(
  rootId: "root-1",
  rootGeneration: BigInt.one,
  availability: availability,
  freshness: freshness,
  freshnessCause: cause,
  continuity: continuity,
  phase: phase,
  phaseStartedAt: DateTime.utc(2026, 9, 23),
  sourceStatus: sourceStatus,
  pendingChangeCount: BigInt.zero,
  retryWaitCount: BigInt.from(retryCount),
  freshnessUnknownCount: BigInt.from(unknownCount),
  recoveryBlocked: recoveryBlocked,
  lastIssueCode: issueCode,
);

class _FeedbackSynchronization extends InertLibrarySynchronization {
  _FeedbackSynchronization(LibraryRootSynchronizationStatus status)
    : _current = _snapshot(status);

  final _changes = StreamController<LibrarySynchronizationSnapshot>.broadcast();
  LibrarySynchronizationSnapshot _current;

  @override
  LibrarySynchronizationSnapshot get current => _current;

  void publish(LibraryRootSynchronizationStatus status, {int revision = 1}) {
    _current = _snapshot(status, revision: revision);
    _changes.add(_current);
  }

  @override
  Stream<LibrarySynchronizationSnapshot> watch() => _changes.stream;

  @override
  Future<void> dispose() => _changes.close();

  static LibrarySynchronizationSnapshot _snapshot(
    LibraryRootSynchronizationStatus status, {
    int revision = 1,
  }) => LibrarySynchronizationSnapshot(
    isRunning: true,
    catalogRevision: BigInt.from(revision),
    appliedMutationCount: 0,
    roots: {status.rootId: status},
  );
}
