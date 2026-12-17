import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_message_text.dart";
import "../../../../app/presentation/ame_motion.dart";
import "../../application/ports/library_catalog.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_notification_actions.dart";
import "../../../../app/presentation/ame_notifications.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../settings/application/ame_preferences.dart";
import "../../application/library_album_pages.dart";
import "../../application/library_browse_admission.dart";
import "../../application/library_catalog.dart";
import "../../application/library_classification_settings.dart";
import "../../application/library_controller.dart";
import "../../application/on_this_day.dart";
import "../../application/library_folder_controller.dart";
import "../../application/library_layout_manifest_catalog.dart";
import "../../application/library_organization_actions.dart";
import "../../application/library_rule_albums.dart";
import "../../application/library_people.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_index_filters.dart";
import "../../application/library_analysis_refresh.dart";
import "../../application/library_analysis_settings.dart";
import "../../domain/library_analysis_settings.dart";
import "../../application/library_places.dart";
import "../../application/library_organization_conflicts.dart";
import "../../application/library_organization_publication.dart";
import "../../application/library_platform_actions.dart";
import "../../application/library_query_projection.dart";
import "../../application/library_review.dart";
import "../../application/library_semantic_search.dart";
import "../../application/library_sidebar_order.dart";
import "../../application/library_synchronization.dart";
import "../../application/library_update_controller.dart";
import "../../application/library_view_preferences.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/gallery_layout_manifest.dart";
import "../../domain/library_folder_models.dart";
import "../../domain/library_models.dart";
import "../../domain/library_rule_albums.dart";
import "../../domain/library_organization.dart";
import "../../domain/library_query_snapshot.dart";
import "../../domain/library_sidebar_order.dart";
import "../../domain/library_state.dart";
import "../../domain/library_synchronization_models.dart";
import "../../domain/library_view_preferences.dart";
import "../coordination/gallery_selection.dart";
import "../library_album_heading.dart";
import "../coordination/library_browse_workspaces.dart";
import "../library_conflict_notifications.dart";
import "../coordination/library_gallery_dimension_publication.dart";
import "../coordination/library_gallery_layout_continuity.dart";
import "../coordination/library_gallery_query_transition.dart";
import "../coordination/library_filmstrip_position.dart";
import "../library_gallery_title.dart";
import "../library_model_installation_notifications.dart";
import "../coordination/library_organization_mode.dart";
import "../library_pending_source.dart";
import "../coordination/library_review_query_transition.dart";
import "../library_search_availability.dart";
import "../coordination/library_search.dart";
import "../library_search_notifications.dart";
import "../library_search_strings.dart";
import "../library_synchronization_notifications.dart";
import "../coordination/library_synchronization_refresh.dart";
import "../coordination/library_slideshow.dart";
import "../coordination/library_viewer_session.dart";
import "../coordination/library_workspace_result_handoff.dart";
import "../library_workbench_destinations.dart";
import "../widgets/library_album_navigation.dart";
import "../widgets/library_memory_album.dart";
import "../widgets/library_memory_navigation.dart";
import "../widgets/library_people_album.dart";
import "../widgets/library_people_navigation.dart";
import "../widgets/library_places_album.dart";
import "../widgets/library_rule_navigation.dart";
import "../widgets/library_memory_controls.dart";
import "../widgets/library_albums_sidebar.dart";
import "../widgets/library_asset_information_sheet.dart";
import "../widgets/library_bottom_feedback.dart";
import "../widgets/library_collection_navigation.dart";
import "../widgets/library_gallery_activity.dart";
import "../widgets/library_gallery_filter.dart";
import "../widgets/library_duplicate_workspace_layout.dart";
import "../widgets/library_organize_tools.dart";
import "../widgets/library_quality_page.dart";
import "../widgets/library_review_scope.dart";
import "../widgets/library_gallery_header.dart";
import "../widgets/library_gallery_layout.dart";
import "../widgets/library_gallery_prepend_compensation.dart";
import "../widgets/library_gallery_scroll_surface.dart";
import "../widgets/library_gallery_states.dart";
import "../widgets/library_gallery_viewport.dart";
import "../widgets/library_gallery_wall.dart";
import "../widgets/library_gallery_reflow.dart";
import "../widgets/library_global_bar.dart";
import "../widgets/library_image_viewer.dart";
import "../widgets/library_navigation.dart";
import "../widgets/library_query_failure_banner.dart";
import "../widgets/library_review_mode_notice.dart";
import "../widgets/library_review_toolbar.dart";
import "../widgets/library_selection_actions.dart";
import "../widgets/library_sidebar_root_removal_dialog.dart";
import "../widgets/library_smart_album_navigation.dart";
import "../widgets/library_sort_rail_projection.dart";
import "../widgets/library_time_navigation.dart";
import "../widgets/library_update_dialog.dart";
import "../widgets/library_viewer_filmstrip.dart";
import "../widgets/library_viewer_gallery_viewport.dart";
import "../widgets/library_viewer_organization_controls.dart";
import "../widgets/library_viewer_transition.dart";
import "../widgets/library_virtual_gallery_geometry.dart";
import "../widgets/library_workbench.dart";
import "../widgets/library_workspace_result_transition.dart";
import "library_duplicates_page.dart";

class UnifiedLibraryScreen extends ConsumerStatefulWidget {
  const UnifiedLibraryScreen({super.key});

  @override
  ConsumerState<UnifiedLibraryScreen> createState() =>
      _UnifiedLibraryScreenState();
}

class _UnifiedLibraryScreenState extends ConsumerState<UnifiedLibraryScreen>
    implements LibraryReviewSurface {
  late final AmeScrollController _galleryScrollController;
  final Set<ScrollPosition> _galleryScrollPositions = {};
  late final LibraryController _libraryController;
  late final AmeNotificationController _notificationController;
  late final LibrarySynchronizationNotifications _synchronizationNotifications;
  late final TextEditingController _searchController;
  late final LibrarySearch _search;
  late final LibrarySearchNotifications _searchNotifications;
  late GallerySelection _selection;
  late String _selectionStableQueryId;
  late GalleryLayoutShape _layoutShape;
  late GalleryThumbnailSize _thumbnailSize;
  late LibraryGalleryDuplicateMode _preferredDuplicateMode;

  bool get _allowMerge =>
      ref
          .read(libraryAnalysisSettingsProvider)
          ?.isActive(LibraryAnalysisFeature.exact) ??
      true;
  bool _isSidebarResizing = false;
  late final LibraryViewerSession _viewer;
  late final LibraryOrganizationMode _review;
  late final LibraryBrowseWorkspaces _browseWorkspaces;
  final _albumHeading = LibraryAlbumHeading();
  final _smartAlbumHeading = LibrarySmartAlbumHeading();
  late final LibraryOrganizationPublication _organizationPublication;
  late final LibraryOrganizationProjectionRegistration _organizationProjection;
  late final LibraryConflictNotifications _conflictNotifications;
  int _timelineSemanticsGeneration = 0;
  final _galleryFocus = FocusNode(debugLabel: "Gallery shortcuts");
  bool _isSelecting = false;
  LibraryGalleryPrependCompensation? _previousWindowCompensation;
  bool get _isRestoringPreviousWindow =>
      _previousWindowCompensation?.isActive ?? false;
  LibraryWorkspace get _destination =>
      ref.read(libraryWorkbenchControllerProvider);
  late final ValueNotifier<_LibraryGalleryLayoutSnapshot?>
  _galleryLayoutSnapshot;
  LibraryGalleryVisiblePosition? _visibleGalleryPosition;
  LibraryGalleryLayoutTransition? _galleryLayoutTransition;
  final _galleryLayoutContinuity = LibraryGalleryLayoutContinuity();
  late final LibraryGalleryQueryTransition _queryTransition;
  late final _resultHandoff = LibraryWorkspaceResultHandoff(
    onPublished: _publishQueryPosition,
  );
  final _filmstripPosition = LibraryFilmstripPosition();
  late final LibraryReviewQueryTransition _reviewQueryTransition;
  late final LibraryQueryProjectionRegistration _queryProjection;
  final LibraryGalleryPositionResolver _galleryPositionResolver =
      LibraryGalleryPositionResolver();
  int _galleryLayoutTransitionGeneration = 0;
  late final LibraryGalleryDimensionPublication _dimensionPublication;
  StreamSubscription<LibraryGalleryLayoutDimensionUpdate>?
  _layoutDimensionSubscription;
  StreamSubscription<LibrarySynchronizationSnapshot>?
  _synchronizationSubscription;
  late LibrarySynchronizationSnapshot _synchronizationSnapshot;
  late final LibrarySynchronizationRefresh _synchronizationRefresh;
  bool _isDisposing = false;

  @override
  void initState() {
    super.initState();
    _galleryScrollController = AmeScrollController(
      onAttach: _handleGalleryScrollPositionAttached,
      onDetach: _handleGalleryScrollPositionDetached,
    );
    _libraryController = ref.read(libraryControllerProvider.notifier);
    _review = LibraryOrganizationMode(ref.read(libraryReviewProvider), this)
      ..addListener(_handleViewerChanged);
    _browseWorkspaces = LibraryBrowseWorkspaces(
      surface: this,
      review: _review,
      quality: ref.read(libraryQualityIndexProvider),
      readLocaleName: () => context.l10n.localeName,
      prepareNavigation: _prepareWorkspaceNavigation,
      publish: (destination) {
        if (_destination != destination &&
            _destination.isBrowsing &&
            destination.isBrowsing &&
            !AmeMotion.disabledOf(context)) {
          _resultHandoff.begin();
        }
        ref
            .read(libraryWorkbenchControllerProvider.notifier)
            .select(destination);
      },
    );
    _organizationPublication = ref.read(libraryOrganizationPublicationProvider);
    _organizationProjection = _organizationPublication.attach(
      _browseWorkspaces,
    );
    _viewer = LibraryViewerSession(
      readLibrary: () => ref.read(libraryControllerProvider),
      loadPrevious: () => _loadPreviousAssetsForViewer(_libraryController),
      loadNext: _libraryController.loadNextPage,
      catalog: ref.read(libraryCatalogProvider),
      onPreviewDemand: _libraryController.updateViewerPreviewDemand,
      onNavigationError: (error) =>
          _publishFailureNotification(AmeLabel.changePhotoFailed, error),
    )..addListener(_handleViewerChanged);
    _notificationController = ref.read(
      ameNotificationControllerProvider.notifier,
    );
    _conflictNotifications = LibraryConflictNotifications(
      _notificationController,
    );
    _synchronizationNotifications = LibrarySynchronizationNotifications(
      notifications: _notificationController,
      readRoots: () => ref.read(libraryControllerProvider).roots,
    );
    _synchronizationRefresh = LibrarySynchronizationRefresh(
      readState: () => ref.read(libraryControllerProvider),
      refresh: (revision) => _libraryController.refreshFromSynchronization(
        catalogRevision: revision,
      ),
      onFailureChanged: _publishSynchronizationRefreshFailure,
    );
    final state = ref.read(libraryControllerProvider);
    final viewPreferences = ref.read(initialLibraryViewPreferencesProvider);
    _preferredDuplicateMode = viewPreferences.duplicateMode;
    _searchController = TextEditingController(text: state.query.searchText);
    _galleryLayoutSnapshot = ValueNotifier(null);
    _selection = GallerySelection.empty(_queryId(state));
    _selectionStableQueryId = _stableQueryId(state);
    _layoutShape = viewPreferences.layoutShape;
    _thumbnailSize = viewPreferences.thumbnailSize;
    _dimensionPublication = LibraryGalleryDimensionPublication(
      readState: () => ref.read(libraryControllerProvider),
      capturePosition: _freezeCurrentGalleryPosition,
      hasPendingTransition: () =>
          _galleryLayoutTransition != null ||
          _queryTransition.pendingPosition != null,
      onUserScrollingChanged: _handleDimensionScrollActivity,
      onPublished: _handleRecoveredDimensionPublication,
    );
    _layoutDimensionSubscription = _libraryController
        .watchLayoutDimensionUpdates()
        .listen(_dimensionPublication.accept);
    final synchronization = ref.read(librarySynchronizationProvider);
    _synchronizationSubscription = synchronization.watch().listen(
      _handleSynchronizationSnapshot,
    );
    _synchronizationSnapshot = synchronization.current;
    _queryTransition = LibraryGalleryQueryTransition(
      readState: () => ref.read(libraryControllerProvider),
      capturePosition: (allowPreviousQueryIdentity) =>
          _freezeCurrentGalleryPosition(
            ref.read(libraryControllerProvider),
            allowPreviousQueryIdentity: allowPreviousQueryIdentity,
          ),
      readViewerAnchor: _readViewerQueryAnchor,
      readViewerBrowseAnchor: _filmstripPosition.read,
      reconcileViewer: _viewer.reconcile,
      onPublished: _resultHandoff.publish,
      onFailed: _dimensionPublication.schedulePublication,
    );
    _queryProjection = _libraryController.queryProjections.attach(
      _queryTransition,
    );
    _reviewQueryTransition = LibraryReviewQueryTransition(
      readState: () => library,
      updateQuery: _libraryController.updateQuery,
      positionTransition: _queryTransition,
    );
    _searchNotifications = LibrarySearchNotifications(_notificationController);
    _search = LibrarySearch(
      text: _searchController,
      readQuery: () => library.query,
      publish: _publishSearchQuery,
      supersedePublication: _libraryController.supersedeQueryRequests,
      allowContent: () => !_review.isActive,
      onFailure: _searchNotifications.setFailure,
      initialMode: viewPreferences.searchMode,
      onModeChanged: (_) => unawaited(_persistViewPreferences()),
      service: ref.read(librarySemanticSearchProvider),
    )..addListener(_handleViewerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _synchronizationNotifications.accept(_synchronizationSnapshot);
      }
    });
    _synchronizationRefresh.queueRevision(
      _synchronizationSnapshot.catalogRevision,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _browseWorkspaces.observeLocale(context.l10n.localeName);
  }

  @override
  void dispose() {
    _isDisposing = true;
    _organizationPublication.detach(_organizationProjection);
    _galleryLayoutContinuity.clear();
    _previousWindowCompensation?.retire();
    _libraryController.queryProjections.detach(_queryProjection);
    _queryTransition.dispose();
    _resultHandoff.dispose();
    _viewer.removeListener(_handleViewerChanged);
    _review.removeListener(_handleViewerChanged);
    _galleryFocus.dispose();
    _browseWorkspaces.dispose();
    _review.dispose();
    _viewer.dispose();
    _search.removeListener(_handleViewerChanged);
    _search.dispose();
    _dimensionPublication.dispose();
    _synchronizationRefresh.dispose();
    unawaited(_layoutDimensionSubscription?.cancel());
    unawaited(_synchronizationSubscription?.cancel());
    for (final position in _galleryScrollPositions) {
      position.isScrollingNotifier.removeListener(
        _synchronizeGalleryScrollActivity,
      );
    }
    _galleryScrollPositions.clear();
    _galleryScrollController.dispose();
    _galleryLayoutSnapshot.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleSynchronizationSnapshot(LibrarySynchronizationSnapshot snapshot) {
    if (!mounted) {
      return;
    }
    _synchronizationNotifications.accept(snapshot);
    setState(() => _synchronizationSnapshot = snapshot);
    _synchronizationRefresh.queueRevision(snapshot.catalogRevision);
  }

  void _publishSynchronizationRefreshFailure(bool hasFailure) {
    if (!mounted) {
      return;
    }
    _synchronizationNotifications.setRefreshFailure(hasFailure);
  }

  void _handleNotificationAction(AmeNotificationEntry notification) {
    if (handleApplicationNotificationAction(context, ref, notification)) return;
    if (notification.actionId == LibrarySearchNotifications.retryAction) {
      unawaited(_search.retry());
      return;
    }
    if (handleLibraryModelInstallationNotification(
      context,
      ref,
      notification,
    )) {
      return;
    }
    if (_conflictNotifications.admit(notification)) {
      unawaited(_showOrganizationConflicts());
      return;
    }
    if (ref
        .read(libraryOrganizationActionsProvider.notifier)
        .handleNotification(notification)) {
      return;
    }
    switch (_synchronizationNotifications.admitAction(notification)) {
      case LibrarySynchronizationRefreshRetry():
        _synchronizationRefresh.retry();
      case LibrarySynchronizationRootUpdate(:final root):
        unawaited(_chooseLibraryRootsToUpdate(root));
      case null:
        break;
    }
  }

  Future<void> _chooseLibraryRootsToUpdate(LibraryRoot initialRoot) async {
    final libraryState = ref.read(libraryControllerProvider);
    if (libraryState.isBusy) {
      return;
    }
    final updateState = ref.read(libraryUpdateControllerProvider);
    final selectedRoots = await showLibraryUpdateDialog(
      context: context,
      roots: libraryState.roots
          .where((root) => root.id != libraryState.retainedScanRootId)
          .toList(),
      activeRootIds: updateState.activeRootIds,
      initialRootId: initialRoot.id,
    );
    if (!mounted || selectedRoots == null || selectedRoots.isEmpty) {
      return;
    }
    ref
        .read(libraryUpdateControllerProvider.notifier)
        .startUpdates(selectedRoots.map((root) => root.id));
  }

  void _showNotificationDetails(AmeNotificationEntry notification) {
    unawaited(
      showAmeNotificationDetails(
        context,
        notification,
        onAction: _handleNotificationAction,
      ),
    );
  }

  void _handleRootRemovalCompleted(int? previous, int next) {
    if (!mounted || next == 0 || previous == next) {
      return;
    }
    final state = ref.read(libraryControllerProvider);
    setState(() {
      _selection = GallerySelection.empty(_queryId(state));
      _selectionStableQueryId = _stableQueryId(state);
      _isSelecting = false;
    });
  }

  void _handleSelectionQueryChanged(
    ({
      String queryId,
      String stableQueryId,
      bool isRemovalCommitted,
      int removalSequence,
    })?
    previous,
    ({
      String queryId,
      String stableQueryId,
      bool isRemovalCommitted,
      int removalSequence,
    })
    next,
  ) {
    if (!mounted || previous == next) {
      return;
    }
    if (next.isRemovalCommitted && previous?.isRemovalCommitted != true) {
      setState(() {
        _selection = GallerySelection.empty(next.queryId);
        _selectionStableQueryId = next.stableQueryId;
        _isSelecting = false;
      });
      return;
    }
    if (next.isRemovalCommitted ||
        previous?.removalSequence != next.removalSequence) {
      return;
    }
    setState(() {
      if (_selectionStableQueryId == next.stableQueryId) {
        _isSelecting = _isSelecting && !_selection.isAllMatching;
        _selection = _selection.rebind(next.queryId);
      } else {
        _selection = GallerySelection.empty(next.queryId);
        _isSelecting = false;
      }
      _selectionStableQueryId = next.stableQueryId;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(libraryAnalysisEventProvider);
    ref.listen(libraryAnalysisEventProvider, (_, event) {
      if (event == null) return;
      final update = LibraryAnalysisRefresh(event, _preferredDuplicateMode);
      final current = library.query;
      final query = _browseWorkspaces.updateScopes(update.apply);
      if (event.feature == LibraryAnalysisFeature.smart) {
        ref.invalidate(libraryClassificationNavigationProvider);
        ref.invalidate(libraryClassificationSettingsProvider);
      }
      if (event.feature == LibraryAnalysisFeature.search &&
          event.change == LibraryAnalysisChange.clear) {
        _search.adopt(query);
      }
      if (query != current || update.refreshes(current)) {
        unawaited(_applyQuery(query, forceRefresh: true));
      }
    });
    for (final index in [
      ?ref.watch(libraryTextIndexProvider),
      ?ref.watch(libraryQualityIndexProvider),
      ?ref.watch(libraryPlacesProvider)?.index,
    ]) {
      ref.listen(libraryIndexErasedProvider(index), (previous, next) {
        if (previous == null || previous == next) return;
        final query = _browseWorkspaces.forgetIndex(index.kind);
        if (query != library.query) {
          unawaited(_applyQuery(query, preserveGalleryPosition: false));
        }
      });
    }
    ref.listen(libraryPersonHeadingProvider, (previous, next) {
      if (previous != null && next == null) {
        _browseWorkspaces.forgetPeople();
        if (library.query.collection is LibraryPersonCollection) {
          unawaited(
            _applyQuery(
              LibraryGalleryQuery(
                collection: const LibraryPeopleCollection(),
                duplicateMode: library.query.duplicateMode,
              ),
              preserveGalleryPosition: false,
            ),
          );
        }
      }
    });
    ref.listen(libraryConflictStatusProvider, (_, next) {
      final status = next.asData?.value;
      if (status != null) _conflictNotifications.accept(status);
    });
    ref.listen(
      libraryControllerProvider.select((state) => state.catalogRevision),
      (_, _) {
        _synchronizationRefresh.publicationChanged();
        unawaited(_review.refreshContinuation());
      },
    );
    ref.listen(
      libraryControllerProvider.select((state) => state.query.collection),
      (previous, next) {
        if (_destination == LibraryWorkspace.albums &&
            !AmeMotion.disabledOf(context)) {
          _resultHandoff.changeAlbum(previous, next);
        }
      },
    );
    ref.listen<int>(
      libraryControllerProvider.select(
        (state) => state.rootRemovalCompletionSequence,
      ),
      _handleRootRemovalCompleted,
    );
    ref.listen<
      ({
        String queryId,
        String stableQueryId,
        bool isRemovalCommitted,
        int removalSequence,
      })
    >(
      libraryControllerProvider.select(
        (state) => (
          queryId: _queryId(state),
          stableQueryId: _stableQueryId(state),
          isRemovalCommitted: state.isRemovalCommitted,
          removalSequence: state.rootRemovalCompletionSequence,
        ),
      ),
      _handleSelectionQueryChanged,
    );
    final state = ref.watch(libraryControllerProvider);
    final workspace = ref.watch(libraryWorkbenchControllerProvider);
    final updateState = ref.watch(libraryUpdateControllerProvider);
    final notifications = ref.watch(ameNotificationControllerProvider);
    _dimensionPublication.synchronizeContext(
      state.catalogRevision,
      state.queryId,
    );
    final amePreferences = ref.watch(amePreferencesControllerProvider);
    final controller = _libraryController;
    final catalogRevision = state.catalogRevision;
    final manifestRequest =
        state.layoutManifest == null &&
            catalogRevision != null &&
            state.queryId.isNotEmpty
        ? LibraryGalleryLayoutManifestRequest(
            query: state.query,
            revision: catalogRevision,
            queryId: state.queryId,
          )
        : null;
    final baseLayoutManifest = manifestRequest == null
        ? state.layoutManifest
        : ref
              .watch(libraryGalleryLayoutManifestProvider(manifestRequest))
              .value;
    final layoutManifest = baseLayoutManifest == null
        ? null
        : _dimensionPublication.manifestWithUpdates(baseLayoutManifest);
    final viewerCatalogAsset = _viewer.retainedAsset;
    final viewerNavigation = _viewer.navigation(_totalItems(state));

    return CallbackShortcuts(
      bindings:
          viewerCatalogAsset == null &&
              _browseWorkspaces.pendingQuery == null &&
              workspace.isBrowsing &&
              (workspace != LibraryWorkspace.albums ||
                  _hasAlbumPhotos(state.query))
          ? {
              const SingleActivator(
                LogicalKeyboardKey.keyA,
                control: true,
              ): () =>
                  _selectAll(state),
              const SingleActivator(LogicalKeyboardKey.escape):
                  _cancelCurrentMode,
              const SingleActivator(LogicalKeyboardKey.keyD, control: true):
                  _clearSelection,
            }
          : {
              const SingleActivator(LogicalKeyboardKey.escape):
                  _cancelCurrentMode,
            },
      child: Focus(
        focusNode: _galleryFocus,
        autofocus: true,
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          body: Stack(
            children: [
              LibraryViewerTransition(
                gallery: LibraryViewerGalleryViewport(
                  isViewerOpen: viewerCatalogAsset != null,
                  child: _buildLibrary(
                    context,
                    state,
                    controller,
                    updateState,
                    layoutManifest,
                    globalBarBuilder: (sidebarWidth) => LibraryGlobalBar(
                      sidebarWidth: sidebarWidth,
                      isSearchEnabled:
                          workspace.isBrowsing &&
                          workspace != LibraryWorkspace.quality &&
                          (workspace != LibraryWorkspace.albums ||
                              _hasAlbumPhotos(
                                _browseWorkspaces.pendingQuery ?? state.query,
                              )) &&
                          canEditLibrarySearch(state),
                      isSearchSuspended: _browseWorkspaces.pendingQuery != null,
                      searchController: _searchController,
                      discovery: _search,
                      notifications: notifications,
                      onNotificationsOpened:
                          _notificationController.markAllRead,
                      onNotificationSelected: _showNotificationDetails,
                    ),
                  ),
                ),
                viewer: viewerCatalogAsset == null
                    ? null
                    : StreamBuilder<void>(
                        stream: controller.watchPreview(
                          viewerCatalogAsset.locationId,
                        ),
                        builder: (context, snapshot) {
                          final viewerAsset = controller.resolvePreview(
                            viewerCatalogAsset,
                          );
                          return LibraryImageViewer(
                            asset: viewerAsset,
                            imageTextQuery:
                                state.query.metadataFilter.imageText,
                            canDelete: !_review.busy,
                            organizationActions:
                                LibraryViewerOrganizationControls(
                                  query: state.query,
                                  collectionActions:
                                      state.query.collection
                                          is LibraryOnThisDayCollection
                                      ? LibraryMemoryControls(
                                          session: _viewer,
                                          count: _totalItems(state),
                                          onHide: () =>
                                              _hideMemory(viewerAsset),
                                        )
                                      : null,
                                  target: LibraryOrganizationTarget.fromAsset(
                                    viewerAsset,
                                  ),
                                  mode: _review,
                                ),
                            operationNotice: LibraryViewerOrganizationNotice(
                              mode: _review,
                            ),
                            sourceNotice: _viewer.sourceNotice,
                            onReloadSource: () {
                              _viewer.reloadSource();
                              if (_viewer.retainedAsset case final asset?) {
                                _review.adoptDisplayedAsset(asset);
                              }
                            },
                            filmstrip: LibraryViewerFilmstrip(
                              position: _filmstripPosition,
                              onScrollActivityChanged:
                                  _handleDimensionScrollActivity,
                              selection: viewerAsset,
                              onSelected: _openAsset,
                              loadPrevious: () =>
                                  _loadPreviousAssetsForViewer(controller),
                            ),
                            wheelBehavior: amePreferences.viewerWheelBehavior,
                            openBehavior: amePreferences.viewerOpenBehavior,
                            position: viewerNavigation.position,
                            totalItems: _totalItems(state),
                            onPrevious:
                                viewerNavigation.canPrevious && !_review.busy
                                ? () => unawaited(
                                    _navigateViewer(
                                      LibraryViewerDirection.previous,
                                    ),
                                  )
                                : null,
                            onNext: viewerNavigation.canNext && !_review.busy
                                ? () => unawaited(
                                    _navigateViewer(
                                      LibraryViewerDirection.next,
                                    ),
                                  )
                                : null,
                            onBack: _closeViewer,
                            onInformation: () =>
                                _showAssetInformation(viewerAsset),
                            onCopyPath: () => _copyAssetPath(viewerAsset),
                            onRevealFile: () => _revealAsset(viewerAsset),
                          );
                        },
                      ),
              ),
              if (viewerCatalogAsset == null)
                LibraryBottomFeedback(
                  onRetryPrimary: _retryLibraryTask,
                  onNotificationAction: _handleNotificationAction,
                  onNotificationAcknowledged: (notification) => unawaited(
                    _searchNotifications.acknowledge(notification, _search),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleGalleryUserScrollActivityChanged(bool isScrolling) {
    if (!mounted || _isDisposing) {
      return;
    }
    _dimensionPublication.setUserScrolling(isScrolling);
  }

  void _handleDimensionScrollActivity(bool isScrolling) {
    _queryTransition.setUserScrolling(isScrolling);
    if (isScrolling) {
      _galleryLayoutTransition?.interrupt();
      _libraryController.queryProjections.invalidatePosition();
    }
  }

  void _handleGalleryScrollPositionAttached(ScrollPosition position) {
    _galleryScrollPositions.add(position);
    position.isScrollingNotifier.addListener(_synchronizeGalleryScrollActivity);
    _synchronizeGalleryScrollActivity();
  }

  void _handleGalleryScrollPositionDetached(ScrollPosition position) {
    _galleryLayoutContinuity.clear();
    position.isScrollingNotifier.removeListener(
      _synchronizeGalleryScrollActivity,
    );
    _galleryScrollPositions.remove(position);
    _synchronizeGalleryScrollActivity();
  }

  void _synchronizeGalleryScrollActivity() {
    _handleGalleryUserScrollActivityChanged(
      _galleryScrollController.isUserScrolling,
    );
  }

  void _handleRecoveredDimensionPublication(
    LibraryGalleryVisiblePosition? anchor,
  ) {
    if (!mounted) {
      return;
    }
    _galleryLayoutContinuity.clear();
    setState(() {
      if (_layoutShape == GalleryLayoutShape.equalHeight && anchor != null) {
        _galleryLayoutTransitionGeneration += 1;
        _galleryLayoutTransition = LibraryGalleryLayoutTransition(
          generation: _galleryLayoutTransitionGeneration,
          position: anchor,
          scrollPosition: _attachedGalleryScrollPosition,
        );
      }
    });
  }

  Widget _buildLibrary(
    BuildContext context,
    LibraryState publishedState,
    LibraryController controller,
    LibraryUpdateState updateState,
    LibraryGalleryLayoutManifest? layoutManifest, {
    required Widget Function(double sidebarWidth) globalBarBuilder,
  }) {
    final state = _browseWorkspaces.presentGallery(publishedState);
    final awaitingWorkspace = _browseWorkspaces.pendingQuery != null;
    final folderTree = ref.watch(libraryFolderControllerProvider);
    final workspace = ref.watch(libraryWorkbenchControllerProvider);
    final selection = _selection;
    final quality = ref.watch(libraryQualityIndexProvider);
    final places = ref.watch(libraryPlacesProvider);
    final people = ref.watch(libraryPeopleProvider);
    final folderController = ref.read(libraryFolderControllerProvider.notifier);
    final collection = state.query.collection;
    final favorites = LibraryCollectionNavigation(
      collection: collection,
      isCompact: false,
      onFavorites: awaitingWorkspace || !LibraryBrowseAdmission(state).canBrowse
          ? null
          : () => unawaited(
              _applyQuery(
                state.query.copyWith(
                  collection: const LibraryGalleryCollection.favorites(),
                  rootId: null,
                  folderRelativePath: null,
                ),
                preserveGalleryPosition: false,
              ),
            ),
    );
    final albumName = collection is LibraryAlbumCollection
        ? _albumHeading.resolve(
            collection.albumId,
            ref.watch(libraryAlbumProvider(collection.albumId)),
          )
        : null;
    final categoryName = collection is LibrarySmartAlbumCollection
        ? _smartAlbumHeading.resolve(
            context.l10n,
            collection.categoryId,
            ref.watch(libraryClassificationCategoriesProvider),
          )
        : null;
    final personName = collection is LibraryPersonCollection
        ? ref.watch(
            libraryPersonHeadingProvider.select(
              (person) =>
                  person != null &&
                      person.id == collection.personId &&
                      person.name.isNotEmpty
                  ? person.name
                  : null,
            ),
          )
        : null;
    final checkingQuality =
        workspace == LibraryWorkspace.quality && quality != null;
    final emptyQuality = checkingQuality && _totalItems(state) == 0;
    final galleryTitle = checkingQuality
        ? context.l10n.qualityTitle
        : libraryGalleryTitle(
            context.l10n,
            state,
            albumName: albumName,
            personName: personName,
            categoryName: categoryName,
          );
    final tools = LibraryOrganizeTools(
      navigation: _browseWorkspaces,
      canBrowse: LibraryBrowseAdmission(state).canBrowse && !_review.busy,
      quality: quality,
    );
    return LibraryWorkbench(
      reviewNavigation: LibraryOrganizeSidebar(
        view: null,
        tools: tools,
        onViewChanged: _browseWorkspaces.showGroupList,
      ),
      globalBarBuilder: globalBarBuilder,
      onWorkspaceSelected: (workspace) {
        unawaited(_selectWorkspace(workspace));
      },
      albumLanding: collection is LibraryAllCollection
          ? LibraryAlbumsLanding(isLoading: state.isRefreshingQuery)
          : null,
      albumsNavigationBuilder: (width) => LibraryAlbumsSidebar(
        width: width,
        child: LibraryAlbumNavigation(
          isActive: workspace == LibraryWorkspace.albums,
          header: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              favorites,
              if (workspace == LibraryWorkspace.albums)
                LibraryMemoryNavigation(
                  collection: collection,
                  enabled:
                      !awaitingWorkspace &&
                      LibraryBrowseAdmission(state).canBrowse,
                  onSelect: _showMemories,
                ),
              if (workspace == LibraryWorkspace.albums)
                LibraryPeopleNavigation(
                  collection: collection,
                  enabled:
                      !awaitingWorkspace &&
                      LibraryBrowseAdmission(state).canBrowse,
                  onSelect: () {
                    if (collection is! LibraryPeopleScope) {
                      _showPeople(const LibraryPeopleCollection());
                    }
                  },
                ),
              if (workspace == LibraryWorkspace.albums)
                LibraryPlacesNavigation(
                  selected: collection is LibraryPlacesCollection,
                  onTap:
                      places != null &&
                          !awaitingWorkspace &&
                          LibraryBrowseAdmission(state).canBrowse
                      ? _showPlaces
                      : null,
                ),
            ],
          ),
          footer: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (workspace == LibraryWorkspace.albums)
                LibraryRuleNavigation(
                  search: _search,
                  collection: collection,
                  enabled:
                      !awaitingWorkspace &&
                      LibraryBrowseAdmission(state).canBrowse,
                ),
              LibrarySmartAlbumNavigation(
                collection: collection,
                enabled:
                    !awaitingWorkspace &&
                    LibraryBrowseAdmission(state).canBrowse,
                onSelect: (category) {
                  _smartAlbumHeading.select(category);
                  unawaited(
                    _applyQuery(
                      state.query.copyWith(
                        collection: LibraryGalleryCollection.smartAlbum(
                          categoryId: category.id,
                        ),
                        rootId: null,
                        folderRelativePath: null,
                      ),
                      preserveGalleryPosition: false,
                    ),
                  );
                },
              ),
            ],
          ),
          collection: collection,
          enabled:
              !awaitingWorkspace && LibraryBrowseAdmission(state).canBrowse,
          onSelect: (album) {
            _albumHeading.select(album);
            unawaited(
              _applyQuery(
                state.query.copyWith(
                  collection: LibraryGalleryCollection.album(album.id),
                  rootId: null,
                  folderRelativePath: null,
                ),
                preserveGalleryPosition: false,
              ),
            );
          },
        ),
      ),
      navigationBuilder: (width) => LibraryNavigation(
        isActive: workspace == LibraryWorkspace.gallery,
        isCompact: false,
        width: width,
        roots: state.roots,
        rootSynchronizationStatuses: _synchronizationSnapshot.roots,
        hasSynchronizationFailure:
            _synchronizationSnapshot.lastErrorCode != null,
        selectedRootId: state.query.rootId,
        collection: state.query.collection,
        selectedFolderRelativePath: state.query.folderRelativePath,
        transientSource: LibraryPendingSource.fromState(state),
        folderTree: folderTree,
        isBusy: state.isBusy,
        isBrowseDisabled:
            awaitingWorkspace || !LibraryBrowseAdmission(state).canBrowse,
        updatingRootIds: updateState.activeRootIds,
        isAddingSourceDisabled:
            updateState.hasActive ||
            state.hasRetainedScan ||
            state.primaryScanSnapshot.hasUnresolvedPublication,
        addingSourceDisabledReason:
            LibraryPendingSource.addFolderDisabledReason(
              context.l10n,
              state.primaryScanSnapshot,
            ),
        retainedScanRootId: state.retainedScanRootId,
        onSelectLibrary: () => _selectLibrary(state),
        onSelectRoot: (root) => _selectRoot(state, root),
        onSelectFolder: (root, folder) => _selectFolder(state, root, folder),
        onExpandFolder: (rootId, parentRelativePath) => _loadFolderBranch(
          folderController,
          state,
          rootId,
          parentRelativePath,
        ),
        onLoadMoreFolders: (rootId, parentRelativePath) => _loadFolderBranch(
          folderController,
          state,
          rootId,
          parentRelativePath,
          loadMore: true,
        ),
        onAddSource: _addSource,
        onUpdateRoot: (root) => unawaited(_chooseLibraryRootsToUpdate(root)),
        onRelocateRoot: (root) =>
            unawaited(controller.chooseDirectoryAndRelocate(root)),
        onOpenRoot: _openRoot,
        onOpenFolder: _openFolder,
        onRemoveRoot: _confirmRemoveRoot,
        onRemoveRoots: (roots) async {
          final removed = await showLibrarySidebarRootRemovalDialog(
            context: context,
            roots: roots,
            controller: controller,
            readState: () => ref.read(libraryControllerProvider),
          );
          if (mounted && removed.isNotEmpty) {
            _publishSuccessNotification(
              AmeRemovedFoldersMessage(removed.length),
            );
          }
          return removed;
        },
        onReorder: (move) => ref
            .read(librarySidebarOrderProvider)
            .move(LibrarySidebarKind.sourceFolders, move),
      ),
      galleryBuilder: (context) => LibraryGalleryActivity(
        controller: controller,
        child: LibraryWorkspaceResultTransition(
          destination: workspace,
          handoff: _resultHandoff,
          hasResults:
              workspace.isBrowsing &&
              (workspace != LibraryWorkspace.albums ||
                  collection is! LibraryAllCollection) &&
              state.catalogRevision != null,
          builder: (context, resultOpacity) {
            final showingPeople =
                collection is LibraryPeopleScope &&
                people != null &&
                workspace == LibraryWorkspace.albums &&
                !awaitingWorkspace;
            final gallery = LibraryGalleryViewport(
              header: ExcludeFocus(
                excluding: awaitingWorkspace,
                child: IgnorePointer(
                  ignoring: awaitingWorkspace,
                  child: LibraryGalleryHeader(
                    onBack: _albumBackAction(state.query),
                    hasPublishedResults:
                        state.catalogRevision != null && !emptyQuality,
                    resultOpacity: resultOpacity,
                    groupFilter: state.query.groupFilter,
                    isReviewing: _review.isActive && !awaitingWorkspace,
                    reviewScope: workspace == LibraryWorkspace.review
                        ? LibraryReviewScope(
                            label: galleryTitle,
                            query: state.query,
                            enabled: _review.isActive && tools.canBrowse,
                            onChanged: (query) => unawaited(
                              _applyQuery(
                                query,
                                preserveGalleryPosition: false,
                              ),
                            ),
                          )
                        : null,
                    reviewToolbar: _review.isActive && !awaitingWorkspace
                        ? LibraryReviewToolbar(
                            mode: _review,
                            counts: state.organizationCounts,
                            onExit: _browseWorkspaces.exitReview,
                          )
                        : null,
                    reviewCounts: _review.isActive && !awaitingWorkspace
                        ? state.organizationCounts
                        : null,
                    onExitReview: _browseWorkspaces.exitReview,
                    selectionToolbar: state.catalogRevision == null
                        ? null
                        : LibrarySelectionActions(
                            selection: _selection,
                            query: state.query,
                            catalogRevision: state.catalogRevision!,
                            onCancel: _clearSelection,
                            enabled:
                                _selection.selectedCount(_totalItems(state)) >
                                    0 &&
                                LibraryBrowseAdmission(state).canBrowse &&
                                !state.isRefreshingQuery,
                            onCommitted: () {
                              if (mounted &&
                                  _selection.sharesIntentWith(selection) &&
                                  _selectionStableQueryId ==
                                      _stableQueryId(state)) {
                                _clearSelection();
                              }
                            },
                          ),
                    filter: checkingQuality
                        ? null
                        : LibraryGalleryFilter(
                            canMergeDuplicates: _allowMerge,
                            qualityIndex: quality,
                            places: collection is LibraryPlacesCollection
                                ? null
                                : places,
                            search:
                                _review.isActive ||
                                    ref.watch(libraryRuleStoreProvider) == null
                                ? null
                                : _search,
                            scopeLabel: galleryTitle,
                            query: state.query,
                            onChanged: _changeGalleryFilter,
                          ),
                    galleryTitle: showingPeople && !_isSelecting
                        ? context.l10n.peopleTitle
                        : galleryTitle,
                    headingLayout: showingPeople
                        ? LibraryHeadingLayout.forPeople(state.query)
                        : LibraryHeadingLayout.standard,
                    semanticSummary: state.query.semanticResults == null
                        ? null
                        : LibrarySearchStrings.coverage(
                            context.l10n,
                            state.query.semanticResults!,
                          ),
                    semanticNotice: state.query.semanticResults == null
                        ? null
                        : LibrarySearchStrings.notice(
                            state.query.semanticResults!,
                          )?.resolve(context.l10n),
                    totalItems:
                        collection is LibrarySmartAlbumCollection ||
                            state.query.semanticResults != null
                        ? _totalItems(state)
                        : state.timeline?.totalSourceItems ??
                              _totalItems(state),
                    mergedItems:
                        collection is! LibrarySmartAlbumCollection &&
                            state.query.duplicateMode ==
                                LibraryGalleryDuplicateMode.merged
                        ? state.timeline?.totalItems
                        : null,
                    selectedCount: _selection.selectedCount(_totalItems(state)),
                    isSelecting: _isSelecting && !awaitingWorkspace,
                    layoutShape: _layoutShape,
                    thumbnailSize: _thumbnailSize,
                    sortKey: state.query.sortKey,
                    sortDirection: state.query.sortDirection,
                    onBeginSelection: emptyQuality ? null : _beginSelection,
                    onCancelSelection: _clearSelection,
                    onSelectAll: emptyQuality ? null : () => _selectAll(state),
                    onLayoutShapeChanged: _changeLayoutShape,
                    onThumbnailSizeChanged: _changeThumbnailSize,
                    onSortKeyChanged: (value) => _changeSortKey(state, value),
                    onSortDirectionChanged: (value) =>
                        _changeSortDirection(state, value),
                  ),
                ),
              ),
              failure: switch (state.queryActivity) {
                LibraryQueryFailed failure => LibraryQueryFailureBanner(
                  onRetry: !LibraryBrowseAdmission(state).canBrowse
                      ? null
                      : () => unawaited(
                          _retryGalleryQuery(failure.requestedQuery),
                        ),
                ),
                _ => null,
              },
              notice: _destination == LibraryWorkspace.review
                  ? LibraryReviewModeNotice(mode: _review)
                  : null,
              isEmpty: state.assets.isEmpty,
              hasPublishedResults: state.catalogRevision != null,
              isLoading:
                  _review.busy ||
                  (state.assets.isEmpty &&
                      (state.status == LibraryStatus.refreshing ||
                          state.isLoadingTimeline)) ||
                  state.isRefreshingQuery ||
                  state.isLoadingPage ||
                  state.isLoadingPreviousPage ||
                  state.isLoadingTimeAnchor ||
                  state.isLoadingVisibleRange,
              body: ExcludeFocus(
                excluding: awaitingWorkspace,
                child: IgnorePointer(
                  ignoring: awaitingWorkspace,
                  child: FadeTransition(
                    opacity: resultOpacity,
                    child: state.catalogRevision != null || !awaitingWorkspace
                        ? _buildGalleryBody(state, controller, layoutManifest)
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            );
            if (checkingQuality) {
              return LibraryQualityPage(
                index: quality,
                gallery: gallery,
                query: state.query,
                revision: state.catalogRevision,
                locked:
                    awaitingWorkspace ||
                    _isSelecting ||
                    _viewer.assetId != null ||
                    !tools.canBrowse,
                onChanged: (query) {
                  if (!mounted ||
                      _destination != LibraryWorkspace.quality ||
                      _browseWorkspaces.pendingQuery != null ||
                      library.query != state.query) {
                    return;
                  }
                  final same =
                      state.query.metadataFilter.quality?.issue ==
                      query.metadataFilter.quality?.issue;
                  unawaited(_applyQuery(query, preserveGalleryPosition: same));
                },
              );
            }
            if (collection is LibraryOnThisDayCollection &&
                collection.year == null &&
                workspace == LibraryWorkspace.albums &&
                !awaitingWorkspace) {
              return LibraryMemoryAlbum(
                state: state,
                collection: collection,
                failure: gallery.failure,
                onOpen: _showMemories,
              );
            }
            if (showingPeople) {
              return LibraryPeopleAlbum(
                people: people,
                collection: collection,
                header: gallery.header,
                gallery: gallery.contentWithoutHeader,
                failure: gallery.failure,
                selecting: _isSelecting || _viewer.assetId != null,
                onSelect: _showPeople,
              );
            }
            if (collection is! LibraryPlacesCollection ||
                places == null ||
                workspace != LibraryWorkspace.albums ||
                awaitingWorkspace) {
              return gallery;
            }
            return LibraryPlacesAlbum(
              places: places,
              query: state.query,
              gallery: gallery,
              failure: gallery.failure,
              onChanged: (query) {
                if (!mounted ||
                    _destination != LibraryWorkspace.albums ||
                    library.query.collection is! LibraryPlacesCollection) {
                  return;
                }
                if (_search.active) {
                  unawaited(_search.changeFilters(query));
                } else {
                  unawaited(_applyQuery(query, preserveGalleryPosition: false));
                }
              },
            );
          },
        ),
      ),
      duplicatesBuilder: (_) => LibraryDuplicatesPage(tools: tools),
      settingsBuilder: (context) =>
          ref.read(librarySettingsDestinationProvider)(
            context,
            hasLibraryRoots: state.roots.isNotEmpty,
            libraryRootIds: {
              for (final root in state.roots)
                if (!state.isRemovalCommitted ||
                    root.id != state.removingRootId)
                  root.id,
            },
          ),
      onSidebarResizeChanged: (resizing) {
        if (mounted && _isSidebarResizing != resizing) {
          setState(() => _isSidebarResizing = resizing);
        }
      },
      onPreferenceError: _publishFailureNotification,
    );
  }

  Widget _buildGalleryBody(
    LibraryState state,
    LibraryController controller,
    LibraryGalleryLayoutManifest? layoutManifest,
  ) {
    if (state.assets.isEmpty) {
      return EmptyLibraryGallery(
        state: state,
        onImport: controller.chooseDirectoryAndScan,
      );
    }
    return ValueListenableBuilder<_LibraryGalleryLayoutSnapshot?>(
      valueListenable: _galleryLayoutSnapshot,
      child: LibraryGalleryWall(
        state: state,
        controller: controller,
        scrollController: _galleryScrollController,
        layoutShape: _layoutShape,
        thumbnailSize: _thumbnailSize,
        selection: _selection,
        isSelecting: _isSelecting,
        isSidebarResizing: _isSidebarResizing,
        onOpen: _openAsset,
        onToggleSelection: _toggleSelection,
        onViewInformation: _showAssetInformation,
        onCopyPath: _copyAssetPath,
        onRevealFile: _revealAsset,
        onFindRelated:
            _destination != LibraryWorkspace.quality && _search.available
            ? _search.findRelated
            : null,
        onVisiblePositionChanged: (position) {
          if (_galleryLayoutTransition == null &&
              _queryTransition.pendingPosition == null) {
            _visibleGalleryPosition = position;
          }
        },
        onVisibleRangeChanged: _dimensionPublication.updateVisibleRange,
        onLoadPrevious: () => _loadPreviousPagePreservingPosition(controller),
        onLayoutChanged: _handleGalleryLayoutChanged,
        layoutManifest: layoutManifest,
        initialQueryWidePosition: _initialQueryWidePosition(state),
        layoutTransition: _galleryLayoutTransition,
        onLayoutTransitionApplied: _completeGalleryLayoutTransition,
        positionResolver: _galleryPositionResolver,
      ),
      builder: (context, snapshot, gallery) {
        final activeSnapshot = snapshot?.matches(state) ?? false
            ? snapshot
            : null;
        return LibraryGalleryScrollSurface(
          controller: _galleryScrollController,
          usePositionRail: !state.query.isChronological,
          scrollIdentity: state.query,
          gallery: gallery!,
          sortProjection: LibrarySortRailProjection(
            timeline: state.timeline,
            metrics: activeSnapshot?.metrics,
          ),
          timeNavigation: _viewer.assetId == null && state.query.isChronological
              ? LibraryTimeNavigation(
                  key: ValueKey<int>(_timelineSemanticsGeneration),
                  isLoading: state.isLoadingTimeline,
                  scrollController: _galleryScrollController,
                  layoutMetrics: activeSnapshot?.metrics,
                  timeline: state.timeline,
                  resolvedTimeAnchor: state.activeTimeAnchor,
                  layoutShape: _layoutShape,
                  virtualGeometry: activeSnapshot?.virtualGeometry,
                  windowStartItemOffset: state.windowStartItemOffset,
                  loadedItemCount: state.assets.length,
                  onSeek: (bucket, itemOffset) =>
                      _seekTimeline(controller, bucket, itemOffset),
                  onBeginNavigation: _beginTimelineNavigation,
                  onCancelSeek: controller.cancelTimeNavigation,
                  onPrefetch: (bucket, itemOffset) =>
                      controller.prefetchTime(bucket, itemOffset: itemOffset),
                )
              : null,
        );
      },
    );
  }

  void _handleViewerChanged() {
    if (mounted && !_isDisposing) {
      final asset = _viewer.retainedAsset;
      if (asset != null && _viewer.sourceNotice == null) {
        _review.reconcileDisplayedAsset(asset);
      }
      setState(() {});
    }
  }

  @override
  LibraryState get library => ref.read(libraryControllerProvider);

  @override
  LibraryReviewBrowseState captureBrowse() => LibraryReviewBrowseState(
    query: library.query,
    selection: _selection,
    isSelecting: _isSelecting,
    position: _freezeCurrentGalleryPosition(library),
  );

  @override
  Future<bool> showReviewQuery(
    LibraryGalleryQuery query, {
    LibraryOrganizationTarget? target,
    LibraryGalleryVisiblePosition? position,
  }) async {
    _previousWindowCompensation?.retire();
    final applied = await _reviewQueryTransition.show(
      query,
      target: target,
      position: position,
    );
    if (!mounted || !applied) return false;
    _search.adopt(query);
    return true;
  }

  @override
  void restoreReviewBrowse(LibraryReviewBrowseState saved) {
    if (!mounted) return;
    setState(() {
      _selection = saved.selection.queryId == _queryId(library)
          ? saved.selection
          : saved.selection.rebind(_queryId(library));
      _selectionStableQueryId = _stableQueryId(library);
      _isSelecting = saved.isSelecting && !_selection.isEmpty;
    });
  }

  @override
  void openReviewImage(LibraryAsset asset) => _viewer.open(asset);

  @override
  void closeReviewImage() => _closeViewer();

  void _openAsset(LibraryAsset asset, {LibraryPlaybackOptions? playback}) {
    if (_review.busy) return;
    _galleryScrollController.stopWheelMotion();
    _review.open(asset);
    _viewer.open(asset, slideshow: playback);
  }

  Future<void> _navigateViewer(LibraryViewerDirection direction) async {
    if (await _viewer.navigate(direction) && _viewer.retainedAsset != null) {
      _review.adoptDisplayedAsset(_viewer.retainedAsset!);
    }
  }

  void _closeViewer() {
    _review.closeCurrent();
    _timelineSemanticsGeneration += 1;
    _viewer.close();
  }

  Future<void> _loadPreviousAssetsForViewer(
    LibraryController controller,
  ) async {
    if (_galleryScrollController.hasClients && !_isRestoringPreviousWindow) {
      await _loadPreviousPagePreservingPosition(controller);
      return;
    }
    await controller.loadPreviousPage();
  }

  void _beginSelection() {
    // The button disappears when the selection toolbar takes its place.
    _galleryFocus.requestFocus();
    setState(() => _isSelecting = true);
  }

  void _toggleSelection(LibraryAsset asset) {
    final totalItems = _totalItems(ref.read(libraryControllerProvider));
    setState(() {
      _selection = _selection.toggle(asset.selectionId);
      _isSelecting = _selection.selectedCount(totalItems) > 0;
    });
  }

  void _selectAll(LibraryState state) {
    if (_totalItems(state) == 0) {
      return;
    }
    setState(() {
      _isSelecting = true;
      _selection = _selection.selectAll();
    });
  }

  void _clearSelection() {
    setState(() {
      _selection = _selection.clear();
      _isSelecting = false;
    });
  }

  Future<void> _selectWorkspace(LibraryWorkspace workspace) =>
      _browseWorkspaces.select(workspace);

  Future<void> _prepareWorkspaceNavigation(LibraryWorkspace workspace) async {
    if (_browseWorkspaces.keepsBrowseForSettings(workspace)) {
      return;
    }
    if (_search.related ||
        (library.query.collection is! LibraryRuleCollection &&
            _search.active &&
            _search.mode == LibrarySearchMode.content)) {
      await _search.clear();
      if (!mounted) return;
    }
    _search.cancelPending();
  }

  Future<LibraryQueryUpdateOutcome> _publishSearchQuery(
    LibraryGalleryQuery query, {
    required bool preservePosition,
  }) async {
    if (_review.isActive) {
      return await _review.changeQuery(query)
          ? LibraryQueryUpdateOutcome.applied
          : LibraryQueryUpdateOutcome.failed;
    }
    return _publishGalleryQuery(
      query,
      preserveGalleryPosition: preservePosition,
    );
  }

  Future<LibraryQueryUpdateOutcome> _applyQuery(
    LibraryGalleryQuery query, {
    bool preserveGalleryPosition = true,
    bool forceRefresh = false,
  }) async {
    if (_review.isActive) {
      return await _review.changeQuery(query)
          ? LibraryQueryUpdateOutcome.applied
          : LibraryQueryUpdateOutcome.failed;
    }
    final current = ref.read(libraryControllerProvider).query;
    final leaving = LibraryRuleCriteria.scopeAfterLeaving(current, query);
    if (_search.active && leaving == null) return _search.changeScope(query);
    query = leaving ?? query;
    if (current.collection != query.collection ||
        current.rootId != query.rootId ||
        current.folderRelativePath != query.folderRelativePath) {
      _search.adopt(query);
    }
    return _publishGalleryQuery(
      query,
      preserveGalleryPosition: preserveGalleryPosition,
      forceRefresh: forceRefresh,
    );
  }

  Future<void> _hideMemory(LibraryAsset asset) async {
    try {
      final preferences = ref.read(amePreferencesControllerProvider);
      await ref
          .read(amePreferencesControllerProvider.notifier)
          .update(
            preferences.copyWith(
              memories: preferences.memories.hide(asset.assetId),
            ),
          );
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.saveGallerySettingsFailed, error);
      }
      return;
    }
    if (!mounted || _viewer.assetId != asset.assetId) return;
    _closeViewer();
    final current = library.query.collection;
    if (current is LibraryOnThisDayCollection) {
      final year = _totalItems(library) > 1 ? current.year : null;
      await _showMemories(ref.read(memoryCollectionProvider).forYear(year));
    }
  }

  bool _hasAlbumPhotos(LibraryGalleryQuery query) => switch (query.collection) {
    LibraryAllCollection() || LibraryPeopleCollection() => false,
    LibraryPlacesCollection() => query.metadataFilter.place != null,
    LibraryOnThisDayCollection(:final year) => year != null,
    _ => true,
  };

  void _showPeople(LibraryPeopleScope collection) {
    if (_destination != LibraryWorkspace.albums ||
        _browseWorkspaces.pendingQuery != null ||
        collection == library.query.collection) {
      return;
    }
    final next = LibraryGalleryQuery(
      collection: collection,
      duplicateMode: library.query.duplicateMode,
    );
    _search.adopt(next);
    unawaited(_applyQuery(next, preserveGalleryPosition: false));
  }

  void _showPlaces() {
    final current = library.query;
    if (current.collection is LibraryPlacesCollection &&
        current.metadataFilter.place == null) {
      return;
    }
    final next = LibraryGalleryQuery(
      collection: const LibraryPlacesCollection(),
      duplicateMode: current.duplicateMode,
    );
    _search.adopt(next);
    unawaited(_applyQuery(next, preserveGalleryPosition: false));
  }

  VoidCallback? _albumBackAction(LibraryGalleryQuery query) =>
      switch (query.collection) {
        LibraryPlacesCollection() when query.metadataFilter.place != null =>
          _showPlaces,
        LibraryOnThisDayCollection(:final year) when year != null =>
          () => unawaited(_showMemories(ref.read(memoryCollectionProvider))),
        _ => null,
      };

  Future<void> _showMemories(
    LibraryOnThisDayCollection collection, {
    String? entryId,
    LibraryPlaybackOptions? playback,
  }) async {
    if (!mounted ||
        _destination != LibraryWorkspace.albums ||
        _browseWorkspaces.pendingQuery != null ||
        _viewer.assetId != null) {
      return;
    }
    final current = library.query;
    final previous = current.collection;
    if (previous == collection ||
        collection.forYear(null) != ref.read(memoryCollectionProvider)) {
      return;
    }
    final continuing =
        previous is LibraryOnThisDayCollection &&
        previous.today == collection.today &&
        previous.year == collection.year;
    final query = continuing
        ? current.copyWith(collection: collection)
        : LibraryGalleryQuery(
            collection: collection,
            duplicateMode: current.duplicateMode,
          );
    if (!continuing) _search.adopt(query);
    final outcome = await _applyQuery(
      query,
      preserveGalleryPosition: continuing,
    );
    if (entryId == null && playback == null) return;
    if (!mounted ||
        outcome != LibraryQueryUpdateOutcome.applied ||
        _destination != LibraryWorkspace.albums ||
        _browseWorkspaces.pendingQuery != null ||
        library.query.collection != collection ||
        _viewer.assetId != null) {
      return;
    }
    final asset = entryId == null
        ? library.assets.firstOrNull
        : library.assets
              .where((photo) => photo.galleryEntryId == entryId)
              .firstOrNull;
    if (asset != null) _openAsset(asset, playback: playback);
  }

  void _changeGalleryFilter(LibraryGalleryQuery query) {
    if (_allowMerge) _preferredDuplicateMode = query.duplicateMode;
    unawaited(
      _search.active && !_review.isActive
          ? _search.changeFilters(query)
          : _applyQuery(query),
    );
    unawaited(_persistViewPreferences(query: query));
  }

  Future<void> _retryGalleryQuery(LibraryGalleryQuery query) async {
    if (await _browseWorkspaces.retry(query) || !mounted) return;
    await _applyQuery(query, forceRefresh: true);
  }

  Future<void> _showOrganizationConflicts() async {
    await _browseWorkspaces.select(LibraryWorkspace.review);
    if (!mounted ||
        _destination != LibraryWorkspace.review ||
        !_review.isActive) {
      return;
    }
    await _review.showConflicts();
  }

  Future<LibraryQueryUpdateOutcome> _publishGalleryQuery(
    LibraryGalleryQuery query, {
    bool preserveGalleryPosition = true,
    bool forceRefresh = false,
  }) {
    if (!_allowMerge &&
        query.duplicateMode != LibraryGalleryDuplicateMode.all) {
      query = query.copyWith(duplicateMode: LibraryGalleryDuplicateMode.all);
    }
    _previousWindowCompensation?.retire();
    final currentQuery = ref.read(libraryControllerProvider).query;
    final retainsFilterContext =
        preserveGalleryPosition &&
        query.rootId == currentQuery.rootId &&
        query.folderRelativePath == currentQuery.folderRelativePath &&
        query.sortKey == currentQuery.sortKey &&
        query.sortDirection == currentQuery.sortDirection;
    Future<LibraryQueryUpdateOutcome> update(LibraryQueryAnchor? anchor) async {
      final controller = ref.read(libraryControllerProvider.notifier);
      final applied = await controller.updateQuery(
        query,
        anchorLocationId: anchor?.requestedLocationId,
        anchorAssetId: anchor?.assetId,
        fallbackGlobalItemIndex: anchor?.fallbackGlobalItemIndex,
        forceRefresh: forceRefresh,
      );
      return applied
          ? LibraryQueryUpdateOutcome.applied
          : LibraryQueryUpdateOutcome.failed;
    }

    if (retainsFilterContext) {
      return _queryTransition.runFilter(update);
    }
    return _queryTransition.run(
      update,
      preservePosition: preserveGalleryPosition,
    );
  }

  LibraryAsset? _readViewerQueryAnchor() {
    final assetId = _viewer.assetId;
    if (assetId == null) {
      return null;
    }
    return _assetByStableIdentity(
          ref.read(libraryControllerProvider).assets,
          assetId,
          _viewer.locationId,
        ) ??
        _viewer.retainedAsset;
  }

  void _publishQueryPosition(LibraryGalleryQueryPublication publication) {
    if (!mounted ||
        _isDisposing ||
        !_queryTransition.isCurrent(publication.generation)) {
      return;
    }
    _previousWindowCompensation?.retire();
    _galleryLayoutContinuity.clear();
    final nextPosition = publication.position;
    if (!publication.preservePosition) {
      _resetGalleryScrollPositions();
    }
    _galleryLayoutSnapshot.value = null;
    setState(() {
      _visibleGalleryPosition = nextPosition;
      if (nextPosition == null) {
        _galleryLayoutTransition = null;
      } else {
        _galleryLayoutTransitionGeneration += 1;
        _galleryLayoutTransition = publication.preservePosition
            ? LibraryGalleryLayoutTransition(
                generation: _galleryLayoutTransitionGeneration,
                position: nextPosition,
                scrollPosition: _attachedGalleryScrollPosition,
                scrollEdge: nextPosition.scrollEdge,
              )
            : LibraryGalleryLayoutTransition.start(
                generation: _galleryLayoutTransitionGeneration,
                position: nextPosition,
              );
      }
    });
    if (!publication.preservePosition) {
      _scheduleGalleryStartReset(publication.generation);
    }
  }

  void _scheduleGalleryStartReset(int requestGeneration) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_queryTransition.isCurrent(requestGeneration)) {
        return;
      }
      _resetGalleryScrollPositions();
    });
  }

  void _resetGalleryScrollPositions() {
    for (final position in _galleryScrollPositions) {
      if ((position.pixels - position.minScrollExtent).abs() >= 0.5) {
        position.jumpTo(position.minScrollExtent);
      }
    }
  }

  void _changeLayoutShape(GalleryLayoutShape value) {
    if (value == _layoutShape) {
      return;
    }
    _beginGalleryLayoutTransition(() => _layoutShape = value);
    unawaited(_persistViewPreferences());
  }

  void _changeThumbnailSize(GalleryThumbnailSize value) {
    if (value == _thumbnailSize) {
      return;
    }
    _beginGalleryLayoutTransition(() => _thumbnailSize = value);
    unawaited(_persistViewPreferences());
  }

  void _beginGalleryLayoutTransition(VoidCallback applyGeometryChange) {
    _previousWindowCompensation?.retire();
    final state = ref.read(libraryControllerProvider);
    final position = _freezeCurrentGalleryPosition(state);
    _dimensionPublication.resetVisibleRange();
    setState(() {
      if (position != null) {
        _galleryLayoutTransitionGeneration += 1;
        _galleryLayoutTransition = _galleryLayoutContinuity.begin(
          generation: _galleryLayoutTransitionGeneration,
          current: position,
          scrollPosition: _attachedGalleryScrollPosition,
        );
      } else {
        _galleryLayoutContinuity.clear();
        _galleryLayoutTransition = null;
      }
      applyGeometryChange();
    });
  }

  LibraryGalleryVisiblePosition? _freezeCurrentGalleryPosition(
    LibraryState state, {
    bool allowPreviousQueryIdentity = false,
  }) {
    bool matchesCurrentIdentity(LibraryGalleryVisiblePosition position) {
      return position.queryId == state.queryId &&
          position.revision == state.catalogRevision;
    }

    final transition = _galleryLayoutTransition;
    final transitionPosition = transition?.position;
    if (transition != null &&
        transitionPosition != null &&
        transition.retainsScrollPosition(_attachedGalleryScrollPosition) &&
        (matchesCurrentIdentity(transitionPosition) ||
            allowPreviousQueryIdentity)) {
      return _positionWithAssetIdentity(transitionPosition, state);
    }
    final pendingPosition = _queryTransition.pendingPosition;
    if (pendingPosition != null &&
        (matchesCurrentIdentity(pendingPosition) ||
            allowPreviousQueryIdentity)) {
      return _positionWithAssetIdentity(pendingPosition, state);
    }
    final resolvedPosition = _resolveCurrentGalleryPosition(state);
    if (resolvedPosition != null && matchesCurrentIdentity(resolvedPosition)) {
      return _positionWithAssetIdentity(resolvedPosition, state);
    }
    final visiblePosition = _visibleGalleryPosition;
    return visiblePosition != null && matchesCurrentIdentity(visiblePosition)
        ? _positionWithAssetIdentity(visiblePosition, state)
        : null;
  }

  LibraryGalleryVisiblePosition? _resolveCurrentGalleryPosition(
    LibraryState state,
  ) {
    if (_galleryScrollController.hasClients) {
      final scrollPosition = _galleryScrollController.position;
      return _galleryPositionResolver
          .resolve(
            queryId: state.queryId,
            revision: state.catalogRevision,
            scrollOffset: scrollPosition.pixels,
            viewportDimension: scrollPosition.viewportDimension,
            manifest: state.layoutManifest,
          )
          ?.withScrollEdge(LibraryGalleryScrollEdge.capture(scrollPosition));
    }
    return null;
  }

  ScrollPosition? get _attachedGalleryScrollPosition =>
      _galleryScrollController.hasClients
      ? _galleryScrollController.position
      : null;

  LibraryGalleryVisiblePosition _positionWithAssetIdentity(
    LibraryGalleryVisiblePosition position,
    LibraryState state,
  ) {
    if (position.assetId != null) {
      return position;
    }
    final asset = _assetByLocation(state.assets, position.locationId);
    if (asset == null) {
      return position;
    }
    return LibraryGalleryVisiblePosition(
      queryId: position.queryId,
      revision: position.revision,
      monthKey: position.monthKey,
      locationId: position.locationId,
      assetId: asset.assetId,
      globalItemIndex: position.globalItemIndex,
      itemFraction: position.itemFraction,
      viewportFraction: position.viewportFraction,
      scrollEdge: position.scrollEdge,
    );
  }

  void _completeGalleryLayoutTransition(int generation) {
    final transition = _galleryLayoutTransition;
    if (!mounted || transition?.generation != generation) {
      return;
    }
    _galleryLayoutContinuity.complete(generation);
    setState(() {
      _visibleGalleryPosition =
          _resolveCurrentGalleryPosition(ref.read(libraryControllerProvider)) ??
          transition?.position;
      _galleryLayoutTransition = null;
    });
    _dimensionPublication.schedulePublication();
  }

  void _changeSortKey(LibraryState state, LibraryGallerySortKey value) {
    final query = state.query.withSortKey(value);
    unawaited(_applyQuery(query));
    unawaited(_persistViewPreferences(query: query));
  }

  void _changeSortDirection(
    LibraryState state,
    LibraryGallerySortDirection value,
  ) {
    final query = state.query.copyWith(sortDirection: value);
    unawaited(_applyQuery(query));
    unawaited(_persistViewPreferences(query: query));
  }

  Future<void> _persistViewPreferences({LibraryGalleryQuery? query}) async {
    final currentQuery = _destination == LibraryWorkspace.quality
        ? _browseWorkspaces.galleryQuery
        : _review.ordinaryQuery ??
              query ??
              ref.read(libraryControllerProvider).query;
    try {
      await ref
          .read(libraryViewPreferenceStoreProvider)
          .saveLibraryViewPreferences(
            LibraryViewPreferences(
              layoutShape: _layoutShape,
              thumbnailSize: _thumbnailSize,
              sortKey: currentQuery.sortKey,
              sortDirection: currentQuery.sortDirection,
              duplicateMode: _allowMerge
                  ? currentQuery.duplicateMode
                  : _preferredDuplicateMode,
              searchMode: _search.selectedMode,
            ),
          );
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.saveGallerySettingsFailed, error);
      }
    }
  }

  void _cancelCurrentMode() {
    if (_viewer.assetId != null) {
      _closeViewer();
      return;
    }
    if (_isSelecting) {
      _clearSelection();
      return;
    }
    if (_destination == LibraryWorkspace.albums) {
      final back = _albumBackAction(library.query);
      if (back != null) {
        back();
        return;
      }
    }
    if (_destination != LibraryWorkspace.gallery) {
      unawaited(_browseWorkspaces.select(LibraryWorkspace.gallery));
    }
  }

  Future<void> _copyAssetPath(LibraryAsset asset) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .copyText(asset.displayPath);
      if (mounted) {
        _publishSuccessNotification(AmeLabel.filePathCopied);
      }
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.copyPathFailed, error);
      }
    }
  }

  Future<void> _revealAsset(LibraryAsset asset) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .revealFile(asset.sourcePath);
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.openInExplorerFailed, error);
      }
    }
  }

  Future<void> _openRoot(LibraryRoot root) async {
    try {
      await ref.read(libraryPlatformActionsProvider).revealDirectory(root.path);
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.openInExplorerFailed, error);
      }
    }
  }

  Future<void> _openFolder(LibraryRoot root, LibraryFolder folder) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .revealLibraryFolder(root.path, folder.relativePath);
    } on Object catch (error) {
      if (mounted) {
        _publishFailureNotification(AmeLabel.openInExplorerFailed, error);
      }
    }
  }

  Future<void> _loadFolderBranch(
    LibraryFolderController controller,
    LibraryState state,
    String rootId,
    String parentRelativePath, {
    bool loadMore = false,
  }) async {
    final revision = state.catalogRevision;
    if (revision == null) {
      return;
    }
    await controller.loadBranch(
      catalogRevision: revision,
      rootId: rootId,
      parentRelativePath: parentRelativePath,
      loadMore: loadMore,
    );
  }

  Future<void> _confirmRemoveRoot(LibraryRoot root) async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.confirmRemoveFolder),
        content: Text(
          context.l10n.confirmRemoveFolderDetail(
            librarySourceName(root.displayPath),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.removeFromAme),
          ),
        ],
      ),
    );
    if (shouldRemove != true || !mounted) {
      return;
    }
    await _removeRootAfterFeedback(root);
  }

  Future<void> _removeRootAfterFeedback(LibraryRoot root) async {
    final controller = _libraryController;
    final prepared = controller.prepareRootRemoval(root);
    if (prepared == null) {
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      controller.abandonRootRemoval(prepared);
      return;
    }
    final didRemove = await controller.executeRootRemoval(prepared);
    if (mounted && didRemove) {
      _publishSuccessNotification(
        AmeRemovedFolderMessage(librarySourceName(root.displayPath)),
      );
    }
  }

  Future<void> _retryLibraryTask() async {
    final state = ref.read(libraryControllerProvider);
    if (state.taskKind == LibraryTaskKind.remove && !state.isRemovalCommitted) {
      for (final root in state.roots) {
        if (root.id == state.removingRootId) {
          await _removeRootAfterFeedback(root);
          return;
        }
      }
      return;
    }
    await _libraryController.retry();
  }

  void _addSource() {
    unawaited(_libraryController.chooseDirectoryAndScan());
  }

  void _selectLibrary(LibraryState state) {
    unawaited(
      _applyQuery(
        state.query.copyWith(
          collection: const LibraryGalleryCollection.library(),
          rootId: null,
          folderRelativePath: null,
        ),
        preserveGalleryPosition: false,
      ),
    );
  }

  void _selectRoot(LibraryState state, LibraryRoot root) {
    unawaited(
      _applyQuery(
        state.query.copyWith(
          collection: const LibraryGalleryCollection.library(),
          rootId: root.id,
          folderRelativePath: null,
        ),
        preserveGalleryPosition: false,
      ),
    );
  }

  void _selectFolder(
    LibraryState state,
    LibraryRoot root,
    LibraryFolder folder,
  ) {
    unawaited(
      _applyQuery(
        state.query.copyWith(
          collection: const LibraryGalleryCollection.library(),
          rootId: root.id,
          folderRelativePath: folder.relativePath,
          includeDescendants: true,
        ),
        preserveGalleryPosition: false,
      ),
    );
  }

  Future<void> _loadPreviousPagePreservingPosition(
    LibraryController controller,
  ) async {
    if (_isRestoringPreviousWindow || !_galleryScrollController.hasClients) {
      return;
    }
    final position = _galleryScrollController.position;
    final previousSnapshot = _galleryLayoutSnapshot.value;
    final compensation = LibraryGalleryPrependCompensation.capture(
      position: position,
      metrics: previousSnapshot?.metrics,
      geometry: previousSnapshot?.virtualGeometry,
      revision: previousSnapshot?.catalogRevision,
    );
    _previousWindowCompensation = compensation;
    try {
      final didLoad = await controller.loadPreviousPage();
      if (!didLoad || !mounted) {
        return;
      }
      await Future<void>.delayed(Duration.zero);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_galleryScrollController.hasClients) {
        return;
      }
      final nextPosition = _galleryScrollController.position;
      final nextSnapshot = _galleryLayoutSnapshot.value;
      if (nextSnapshot == null) {
        return;
      }
      final target = compensation.resolve(
        position: nextPosition,
        metrics: nextSnapshot.metrics,
        geometry: nextSnapshot.virtualGeometry,
        revision: nextSnapshot.catalogRevision,
      );
      if (target != null && (target - nextPosition.pixels).abs() > 0.01) {
        nextPosition.jumpTo(target);
      }
    } finally {
      compensation.retire();
      if (identical(_previousWindowCompensation, compensation)) {
        _previousWindowCompensation = null;
      }
    }
  }

  Future<bool> _seekTimeline(
    LibraryController controller,
    LibraryTimeBucket bucket,
    int itemOffset,
  ) async {
    final didSeek = await controller.jumpToTime(bucket, itemOffset: itemOffset);
    if (!mounted) {
      return false;
    }
    if (!didSeek) {
      final error = ref
          .read(libraryControllerProvider)
          .timeNavigationErrorMessage;
      if (error != null) {
        _publishFailureNotification(AmeLabel.seekDateFailed, error);
      }
    }
    return didSeek;
  }

  void _beginTimelineNavigation() {
    _queryTransition.beginNavigation();
    _libraryController.queryProjections.invalidatePosition();
    _galleryLayoutContinuity.clear();
    setState(() => _galleryLayoutTransition = null);
    _previousWindowCompensation?.retire();
    _dimensionPublication.beginNavigation();
  }

  void _handleGalleryLayoutChanged(
    LibraryGalleryLayoutMetrics nextMetrics,
    LibraryVirtualGalleryGeometry nextVirtualGeometry,
  ) {
    if (!mounted) {
      return;
    }
    final currentState = ref.read(libraryControllerProvider);
    if (currentState.windowStartItemOffset !=
            nextVirtualGeometry.windowStartItemOffset ||
        currentState.assets.length != nextVirtualGeometry.loadedItemCount ||
        currentState.queryId != nextVirtualGeometry.queryId) {
      return;
    }
    final previousSnapshot = _galleryLayoutSnapshot.value;
    final previousMetrics = previousSnapshot?.metrics;
    final previousVirtualGeometry = previousSnapshot?.virtualGeometry;
    final hasSameMetrics =
        previousMetrics?.hasSameGeometry(nextMetrics) ?? false;
    final hasCurrentSnapshot = previousSnapshot?.matches(currentState) ?? false;
    if (hasCurrentSnapshot && hasSameMetrics && nextMetrics.isQueryWide) {
      return;
    }
    if (hasCurrentSnapshot &&
        hasSameMetrics &&
        (previousVirtualGeometry?.hasSameGeometry(nextVirtualGeometry) ??
            false)) {
      return;
    }
    _galleryLayoutSnapshot.value = _LibraryGalleryLayoutSnapshot(
      metrics: nextMetrics,
      virtualGeometry: nextVirtualGeometry,
      catalogRevision: currentState.catalogRevision,
    );
    if (_galleryLayoutTransition != null) {
      return;
    }
    if (nextMetrics.isQueryWide) {
      return;
    }
    final anchorItemIndex = _visibleGalleryPosition?.globalItemIndex;
    final previousAnchorOffset = anchorItemIndex == null
        ? null
        : previousMetrics?.offsetForGlobalItemIndex(anchorItemIndex);
    final nextAnchorOffset = anchorItemIndex == null
        ? null
        : nextMetrics.offsetForGlobalItemIndex(anchorItemIndex);
    final previousPixels = _galleryScrollController.hasClients
        ? _galleryScrollController.position.pixels
        : 0.0;
    final previousValue = previousVirtualGeometry?.valueForScrollOffset(
      previousPixels,
    );
    if (_isRestoringPreviousWindow || !_galleryScrollController.hasClients) {
      return;
    }
    final position = _galleryScrollController.position;
    final previousAnchorPixels =
        previousAnchorOffset == null || previousVirtualGeometry == null
        ? null
        : previousAnchorOffset +
              (previousMetrics?.isQueryWide ?? false
                  ? 0
                  : previousVirtualGeometry.leadingExtent);
    final nextAnchorPixels = nextAnchorOffset == null
        ? null
        : nextAnchorOffset +
              (nextMetrics.isQueryWide ? 0 : nextVirtualGeometry.leadingExtent);
    final target = previousAnchorPixels != null && nextAnchorPixels != null
        ? previousPixels + nextAnchorPixels - previousAnchorPixels
        : previousValue == null
        ? previousPixels
        : nextVirtualGeometry.scrollOffsetForValue(previousValue);
    final boundedTarget = target
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((position.pixels - boundedTarget).abs() >= 0.5) {
      position.jumpTo(boundedTarget);
    }
  }

  Future<void> _showAssetInformation(LibraryAsset asset) =>
      showLibraryAssetInformation(
        context,
        asset,
        places: ref.read(libraryPlacesProvider),
      );

  LibraryGalleryVisiblePosition? _initialQueryWidePosition(LibraryState state) {
    final revision = state.catalogRevision;
    if (revision == null || state.assets.isEmpty) {
      return null;
    }
    final visiblePosition = _visibleGalleryPosition;
    final manifest = state.layoutManifest;
    if (visiblePosition != null && manifest != null) {
      final rebased = rebaseLibraryGalleryPosition(visiblePosition, manifest);
      if (rebased != null) return rebased;
    }
    final loadedEnd = state.windowStartItemOffset + state.assets.length;
    if (visiblePosition != null &&
        visiblePosition.queryId == state.queryId &&
        visiblePosition.revision == revision &&
        visiblePosition.globalItemIndex >= state.windowStartItemOffset &&
        visiblePosition.globalItemIndex < loadedEnd) {
      return _positionWithAssetIdentity(visiblePosition, state);
    }
    return LibraryGalleryVisiblePosition(
      queryId: state.queryId,
      revision: revision,
      monthKey: state.timeline?.buckets.firstOrNull?.monthKey,
      locationId: state.assets.first.locationId,
      assetId: state.assets.first.assetId,
      globalItemIndex: state.windowStartItemOffset,
      itemFraction: 0,
      viewportFraction: 0,
      scrollEdge: state.windowStartItemOffset == 0
          ? LibraryGalleryScrollEdge.start
          : null,
    );
  }

  void _publishSuccessNotification(AmeMessage message) {
    _notificationController.publish(
      AmeNotificationDraft(
        title: message,
        message: const AmeRawMessage(""),
        severity: AmeNotificationSeverity.success,
      ),
    );
  }

  void _publishFailureNotification(AmeMessage title, Object error) {
    _notificationController.publish(
      AmeNotificationDraft(
        title: title,
        message: switch (error) {
          LibraryCatalogFailure(code: "viewer_query_snapshot_stale") =>
            AmeLabel.organizationLibraryUpdating,
          LibraryCatalogFailure(code: "viewer_page_load_failed") =>
            AmeLabel.organizationViewChanged,
          _ => AmeLabel.operationFailedDetails,
        },
        severity: AmeNotificationSeverity.error,
        detail: AmeRawMessage(error.toString()),
        isPersistent: true,
      ),
    );
  }

  static String _queryId(LibraryState state) {
    if (state.queryId.isNotEmpty) {
      return "${state.catalogRevision ?? BigInt.zero}:${state.queryId}";
    }
    return "${state.catalogRevision ?? BigInt.zero}:${state.query.hashCode}";
  }

  static String _stableQueryId(LibraryState state) {
    return state.queryId.isNotEmpty
        ? state.queryId
        : state.query.hashCode.toString();
  }

  static int _totalItems(LibraryState state) {
    return state.timeline?.totalItems ??
        state.roots.fold(0, (sum, root) => sum + root.assetCount);
  }

  static LibraryAsset? _assetByLocation(
    List<LibraryAsset> assets,
    String locationId,
  ) {
    for (final asset in assets) {
      if (asset.locationId == locationId) {
        return asset;
      }
    }
    return null;
  }

  static LibraryAsset? _assetByStableIdentity(
    List<LibraryAsset> assets,
    String assetId,
    String? preferredLocationId,
  ) {
    for (final asset in assets) {
      if (asset.assetId == assetId) {
        if (preferredLocationId == null ||
            asset.locationId == preferredLocationId) {
          return asset;
        }
      }
    }
    return null;
  }
}

class _LibraryGalleryLayoutSnapshot {
  const _LibraryGalleryLayoutSnapshot({
    required this.metrics,
    required this.virtualGeometry,
    required this.catalogRevision,
  });

  final LibraryGalleryLayoutMetrics metrics;
  final LibraryVirtualGalleryGeometry virtualGeometry;
  final BigInt? catalogRevision;

  bool matches(LibraryState state) {
    if (virtualGeometry.queryId != state.queryId ||
        catalogRevision != state.catalogRevision) {
      return false;
    }
    if (metrics.isQueryWide) {
      return virtualGeometry.totalItemCount ==
          (state.timeline?.totalItems ?? state.assets.length);
    }
    return virtualGeometry.windowStartItemOffset ==
            state.windowStartItemOffset &&
        virtualGeometry.loadedItemCount == state.assets.length;
  }
}
