import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/notifications/ame_notification_controller.dart";
import "../../application/library_analysis_catalog.dart";
import "../../application/library_analysis_workers.dart";
import "../../application/library_browse_admission.dart";
import "../../application/library_catalog.dart";
import "../../application/library_classification_lifecycle.dart";
import "../../application/library_controller.dart";
import "../../application/library_exact_analysis_controller.dart";
import "../../application/library_exact_analysis_publication.dart";
import "../../application/library_exact_analysis_scheduler.dart";
import "../../application/library_similar_analysis_scheduler.dart";
import "../library_classification_notifications.dart";

/// Bridges catalog publication and foreground input to the analysis scheduler.
class LibraryAnalysisActivity extends ConsumerStatefulWidget {
  const LibraryAnalysisActivity({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<LibraryAnalysisActivity> createState() =>
      _LibraryAnalysisActivityState();
}

class _LibraryAnalysisActivityState
    extends ConsumerState<LibraryAnalysisActivity> {
  late final LibraryAnalysisWorkers _workers;
  late final LibraryExactAnalysisPublication _publication;

  @override
  void initState() {
    super.initState();
    _publication = LibraryExactAnalysisPublication(
      ref.read(libraryExactAnalysisControllerProvider),
      catalog: ref.read(libraryCatalogProvider),
      readPublishedRevision: () =>
          ref.read(libraryControllerProvider).catalogRevision,
      canRefresh: () => LibraryBrowseAdmission(
        ref.read(libraryControllerProvider),
      ).canRefreshInBackground,
      refresh: ({required catalogRevision}) => ref
          .read(libraryControllerProvider.notifier)
          .refreshFromSynchronization(catalogRevision: catalogRevision),
    );
    final classification = ref.read(libraryClassificationLifecycleProvider);
    _workers = LibraryAnalysisWorkers(
      exact: ref.read(libraryExactAnalysisSchedulerProvider),
      similar: ref.read(librarySimilarAnalysisSchedulerProvider),
      classification: classification,
    );
    final notifications = LibraryClassificationNotifications(
      ref.read(ameNotificationControllerProvider.notifier),
    );
    ref.listenManual(
      libraryClassificationLifecycleProvider.select((owner) => owner?.error),
      (_, _) => Future<void>.microtask(() {
        if (mounted) notifications.accept(classification?.error);
      }),
      fireImmediately: true,
    );
    if (!_workers.isActive) return;
    ref.listenManual(libraryAnalysisCatalogProvider, (previous, next) {
      _workers.accept(previous, next);
      if (_publication.hasFailure && !next.work.isBusy) {
        final target = analysisRetryTarget(ref.read(libraryControllerProvider));
        if (target != null) _publication.retry();
      }
    }, fireImmediately: true);
    ref.listenManual(libraryControllerProvider.select(analysisRetryTarget), (
      _,
      ready,
    ) {
      if (ready != null) _publication.retry();
    });
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _workers.browsingActivity();
    }
    return false;
  }

  @override
  void dispose() {
    _publication.dispose();
    if (_workers.isActive) {
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
    _workers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _workers.browsingActivity(),
    onPointerMove: (_) => _workers.browsingActivity(),
    onPointerSignal: (_) => _workers.browsingActivity(),
    child: widget.child,
  );
}
