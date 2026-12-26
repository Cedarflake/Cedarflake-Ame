import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../../../app/presentation/ame_tray.dart";
import "../../application/library_controller.dart";
import "../../application/library_duplicate_review.dart";
import "../../application/library_duplicate_review_controller.dart";
import "../../application/library_exact_analysis_controller.dart";
import "../../application/library_gallery_duplicates.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_analysis_settings.dart";
import "../../application/library_similar_analysis_controller.dart";
import "../../application/library_similar_review_controller.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_similar_review.dart";
import "../coordination/library_duplicate_workspace.dart";
import "../coordination/library_similar_results_refresh.dart";
import "../widgets/library_duplicate_degree_menu.dart";
import "../widgets/library_duplicate_cleanup_action.dart";
import "../widgets/library_duplicate_locations_sheet.dart";
import "../widgets/library_duplicate_results.dart";
import "../widgets/library_duplicate_review_header.dart";
import "../widgets/library_duplicate_review_viewer.dart";
import "../widgets/library_duplicate_workspace_layout.dart";
import "../coordination/library_organize_tools.dart";
import "../widgets/library_gallery_message.dart";
import "../widgets/library_gallery_viewport.dart";
import "../widgets/library_group_transition.dart";
import "../widgets/library_image_comparison.dart";
import "../widgets/library_path_text.dart";
import "../widgets/library_viewer_fade.dart";
import "../widgets/library_viewer_launch.dart";

class LibraryDuplicatesPage extends ConsumerStatefulWidget {
  const LibraryDuplicatesPage({this.tools, super.key});

  final LibraryOrganizeTools? tools;
  @override
  ConsumerState<LibraryDuplicatesPage> createState() =>
      _LibraryDuplicatesPageState();
}

class _LibraryDuplicatesPageState extends ConsumerState<LibraryDuplicatesPage> {
  late final LibraryExactAnalysisController _exactAnalysis;
  late final LibrarySimilarAnalysisController _similarAnalysis;
  late final LibraryDuplicateWorkspace _workspace;
  late final LibraryPhotoIndexController? _quality;
  int _qualityCursor = 0;
  late final LibrarySimilarResultsRefresh _similarResultsRefresh;
  bool _exactRunning = false;
  bool _similarRunning = false;
  bool _viewerOpen = false;
  bool _catalogPending = false;

  @override
  void initState() {
    super.initState();
    _exactAnalysis = ref.read(libraryExactAnalysisControllerProvider);
    _similarAnalysis = ref.read(librarySimilarAnalysisControllerProvider);
    _workspace = LibraryDuplicateWorkspace(
      exact: LibraryDuplicateReviewController(
        ref.read(libraryDuplicateReviewProvider),
      ),
      similar: LibrarySimilarReviewController(
        ref.read(librarySimilarReviewProvider),
      ),
    );
    _quality = ref.read(libraryQualityIndexProvider);
    _qualityCursor = _quality?.status.cursor ?? 0;
    _quality?.addListener(_qualityChanged);
    _exactRunning = _exactAnalysis.isRunning;
    _similarRunning = _similarAnalysis.isRunning;
    _exactAnalysis.addListener(_analysisChanged);
    _similarAnalysis.addListener(_analysisChanged);
    _similarResultsRefresh = LibrarySimilarResultsRefresh(
      analysis: _similarAnalysis,
      refresh: _refreshSimilarResults,
    );
    ref.listenManual(libraryAnalysisEventProvider, (_, event) {
      if (event != null && !event.feature.usesModel) _catalogChanged();
    });
    ref.listenManual(
      libraryControllerProvider.select((value) => value.catalogRevision),
      (_, _) => _catalogChanged(),
    );
    ref.listenManual(libraryWorkbenchControllerProvider, (previous, next) {
      if (next == LibraryWorkspace.duplicates) {
        final choice = widget.tools?.navigation.takeGroupChoice();
        if (choice != null && choice != _workspace.view) {
          unawaited(_workspace.showView(choice));
        }
      }
      if (previous == LibraryWorkspace.duplicates &&
          next != LibraryWorkspace.duplicates &&
          _workspace.hasMembers) {
        unawaited(_workspace.showView(_workspace.view));
      }
    });
    unawaited(
      _workspace.showView(
        widget.tools?.navigation.takeGroupChoice() ??
            LibraryDuplicateView.exact,
      ),
    );
  }

  void _analysisChanged() {
    if ((_exactRunning && !_exactAnalysis.isRunning) ||
        (_similarRunning && !_similarAnalysis.isRunning)) {
      _catalogChanged();
    }
    _exactRunning = _exactAnalysis.isRunning;
    _similarRunning = _similarAnalysis.isRunning;
  }

  void _qualityChanged() {
    final status = _quality!.status;
    if (status.stage != LibraryIndexStage.finished &&
        status.stage != LibraryIndexStage.off) {
      return;
    }
    if (_qualityCursor == status.cursor) return;
    _qualityCursor = status.cursor;
    // The viewer revalidates on return. Don't disturb an open comparison.
    if (_workspace.isSimilar && !_viewerOpen) {
      unawaited(_workspace.similar.catalogChanged());
    }
  }

  void _catalogChanged() {
    if (_viewerOpen) {
      _catalogPending = true;
    } else {
      unawaited(_workspace.catalogChanged());
    }
  }

  Future<void> _refreshSimilarResults() {
    if (_viewerOpen ||
        _workspace.hasMembers ||
        _workspace.view == LibraryDuplicateView.exact ||
        _workspace.similar.groupWindow.isReading ||
        ref.read(libraryWorkbenchControllerProvider) !=
            LibraryWorkspace.duplicates) {
      return Future.value();
    }
    return _workspace.similar.catalogChanged();
  }

  @override
  void dispose() {
    _quality?.removeListener(_qualityChanged);
    _similarResultsRefresh.dispose();
    _exactAnalysis.removeListener(_analysisChanged);
    _similarAnalysis.removeListener(_analysisChanged);
    _workspace.dispose();
    super.dispose();
  }

  Future<void> _preferExact(LibraryAsset? asset) async {
    if (await _workspace.exact.prefer(asset) && mounted) {
      await ref.read(libraryControllerProvider.notifier).refreshCurrentQuery();
    }
  }

  Future<void> _ignore() => _workspace.isSimilar
      ? _workspace.similar.setIgnored(!_workspace.ignored)
      : _workspace.exact.setIgnored(!_workspace.ignored);

  Future<void> _locations(LibrarySimilarMember member) async {
    try {
      final revision = ref.read(libraryControllerProvider).catalogRevision;
      final service = ref.read(libraryGalleryDuplicatesProvider);
      if (revision == null || service == null) {
        throw StateError("Catalog unavailable");
      }
      final groups = await service.load(revision, [member.asset.locationId]);
      if (!mounted) return;
      final group = groups[member.asset.locationId];
      if (group == null) throw StateError("Duplicate locations changed");
      await showAmeTray<void>(
        context: context,
        enableDrag: true,
        builder: (_) => LibraryDuplicateLocationsSheet(
          group: group,
          currentLocationId: member.asset.locationId,
        ),
      );
    } on Object {
      if (mounted) {
        showAmeTransientFeedback(
          context,
          message: context.l10n.resultsUnavailable,
          severity: AmeNotificationSeverity.error,
          action: (
            label: context.l10n.retry,
            invoke: () => unawaited(_locations(member)),
          ),
        );
      }
    }
  }

  Future<void> _view(
    WidgetBuilder builder, {
    LibraryViewerOrigin? origin,
  }) async {
    if (_viewerOpen) return;
    _workspace.exact.memberWindow.cancelRead();
    _workspace.similar.memberWindow.cancelRead();
    setState(() => _viewerOpen = true);
    try {
      await Navigator.of(context).push<void>(
        LibraryViewerRoute(context: context, builder: builder, origin: origin),
      );
    } finally {
      if (mounted) {
        setState(() => _viewerOpen = false);
        final changed = _catalogPending;
        _catalogPending = false;
        await _workspace.catalogChanged(keepComparison: !changed);
      }
    }
  }

  Future<void> _open(LibraryAsset asset, int index) {
    final pageKey = _workspace.pageKey;
    return _view(
      (context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: LibraryDuplicateReviewViewer(
          initialAsset: asset,
          initialIndex: index,
          totalCount: _workspace.itemCount,
          loadAsset: (index) async {
            if (_workspace.isSimilar) {
              await _workspace.similar.memberWindow.retryRange(
                index,
                index + 1,
              );
            } else {
              await _workspace.exact.memberWindow.retryRange(index, index + 1);
            }
            return _workspace.pageKey == pageKey
                ? _workspace.assetAt(index)
                : null;
          },
          onBack: () => Navigator.of(context).pop(),
        ),
      ),
      origin: LibraryViewerOriginScope.of(context)?.take(),
    );
  }

  Future<void> _compare() {
    final selected = _workspace.comparison;
    if (selected.length != 2) return Future.value();
    return _view(
      (context) => LibraryImageComparison(
        left: selected.first,
        right: selected.last,
        onBack: () => Navigator.of(context).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _workspace,
      _exactAnalysis,
      _similarAnalysis,
    ]),
    builder: (context, child) {
      final representative = _workspace.representative;
      final isEmpty = _workspace.loadFailed || _workspace.itemCount == 0;
      final title = representative == null
          ? switch (_workspace.view) {
              LibraryDuplicateView.exact => context.l10n.duplicatePhotos,
              LibraryDuplicateView.ignored => context.l10n.ignored,
              LibraryDuplicateView.similar => context.l10n.similarPhotos,
            }
          : displayLibraryFileName(representative.displayPath);
      return TickerMode(
        enabled: !_viewerOpen,
        child: LibraryDuplicateWorkspaceLayout(
          view: _workspace.view,
          tools: widget.tools,
          onViewChanged: (view) => unawaited(_workspace.showView(view)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
            child: LibraryGalleryViewport(
              isEmpty: isEmpty,
              isLoading: _workspace.loading,
              hasPublishedResults: _workspace.hasLoadedContent,
              showContentIndicator: !_workspace.hasLoadedContent,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LibraryDuplicateReviewHeader(
                    title: title,
                    totalGroups:
                        _workspace.loadFailed ||
                            (_workspace.loading && _workspace.groupCount == 0)
                        ? null
                        : _workspace.groupCount,
                    onBack: !_workspace.hasMembers
                        ? null
                        : () => unawaited(_workspace.showView(_workspace.view)),
                    actions: !_workspace.hasMembers
                        ? Wrap(
                            key: const Key("duplicate-review-actions"),
                            alignment: WrapAlignment.end,
                            spacing: 0,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (_workspace.view ==
                                  LibraryDuplicateView.similar)
                                LibraryDuplicateDegreeMenu(
                                  degree: _workspace.similar.degree,
                                  onChanged: (degree) => unawaited(
                                    _workspace.showView(
                                      LibraryDuplicateView.similar,
                                      degree: degree,
                                    ),
                                  ),
                                ),
                              LibraryDuplicateCleanupAction(
                                workspace: _workspace,
                              ),
                            ],
                          )
                        : Wrap(
                            key: const Key("duplicate-review-actions"),
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            children: [
                              LibraryDuplicateCleanupAction(
                                workspace: _workspace,
                              ),
                              TextButton.icon(
                                onPressed: _workspace.comparison.length == 2
                                    ? () => unawaited(_compare())
                                    : null,
                                icon: const Icon(Symbols.compare_rounded),
                                label: Text(context.l10n.comparePhotos),
                              ),
                              TextButton.icon(
                                onPressed:
                                    _workspace.saving ||
                                        _workspace.loading ||
                                        _workspace.loadFailed
                                    ? null
                                    : () => unawaited(_ignore()),
                                icon: Icon(
                                  _workspace.ignored
                                      ? Symbols.visibility_rounded
                                      : Symbols.visibility_off_rounded,
                                ),
                                label: Text(
                                  _workspace.ignored
                                      ? context.l10n.restoreGroup
                                      : context.l10n.ignoreGroup,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              failure: _workspace.saveFailed
                  ? Padding(
                      padding: EdgeInsets.only(
                        left: _workspace.hasMembers
                            ? LibraryDuplicateReviewHeader.backInset
                            : 0,
                      ),
                      child: Text(
                        context.l10n.selectionSaveFailed,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    )
                  : null,
              body: LibraryGroupTransition(
                key: ValueKey((
                  _workspace.view,
                  _workspace.similar.effectiveDegree,
                )),
                members: _workspace.hasMembers,
                ready:
                    !_workspace.hasMembers ||
                    _workspace.hasLoadedContent ||
                    !_workspace.loading,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: isEmpty ? 0 : 12,
                    left: _workspace.hasMembers
                        ? LibraryDuplicateReviewHeader.backInset
                        : 0,
                  ),
                  child: _workspace.loadFailed
                      ? LibraryGalleryMessage(
                          icon: Symbols.error_outline_rounded,
                          title: context.l10n.resultsUnavailable,
                          action: TextButton(
                            onPressed: () => unawaited(_workspace.refresh()),
                            child: Text(context.l10n.retry),
                          ),
                        )
                      : LibraryDuplicateResults(
                          workspace: _workspace,
                          analyzing:
                              _workspace.view == LibraryDuplicateView.similar
                              ? _similarAnalysis.isRunning
                              : _exactAnalysis.isRunning,
                          onOpen: (asset, index) =>
                              unawaited(_open(asset, index)),
                          onPreferExact: (asset) =>
                              unawaited(_preferExact(asset)),
                          onLocations: (member) =>
                              unawaited(_locations(member)),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
