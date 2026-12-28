import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_motion.dart";
import "../../../../app/presentation/ame_notifications.dart";
import "../../../settings/application/ame_preferences.dart";
import "../../application/library_analysis_settings.dart";
import "../../application/library_browse_admission.dart";
import "../../application/library_browse_frame.dart";
import "../../application/library_catalog.dart";
import "../../application/library_controller.dart";
import "../../application/library_organization_conflicts.dart";
import "../../application/library_organization_publication.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_review.dart";
import "../../application/library_semantic_search.dart";
import "../../application/library_synchronization.dart";
import "../../application/library_view_preferences.dart";
import "../../application/library_workbench_controller.dart";
import "../../application/on_this_day.dart";
import "../../domain/library_analysis_settings.dart";
import "../../domain/library_models.dart";
import "../../domain/library_organization.dart";
import "../../domain/library_state.dart";
import "../coordination/library_album_destinations.dart";
import "../coordination/library_browse_workspaces.dart";
import "../coordination/library_filmstrip_position.dart";
import "../coordination/library_gallery_geometry.dart";
import "../coordination/library_gallery_position.dart";
import "../coordination/library_organization_mode.dart";
import "../coordination/library_organize_tools.dart";
import "../coordination/library_search.dart";
import "../coordination/library_source_actions.dart";
import "../coordination/library_viewer_session.dart";
import "../coordination/library_workbench_notifications.dart";
import "../coordination/library_workbench_queries.dart";
import "../coordination/library_workbench_selection.dart";
import "../coordination/library_workbench_viewer.dart";
import "../coordination/library_workspace_result_handoff.dart";
import "../library_analysis_projection.dart";
import "../library_workbench_destinations.dart";
import "../widgets/library_bottom_feedback.dart";
import "../widgets/library_duplicate_workspace_layout.dart";
import "../widgets/library_global_bar.dart";
import "../widgets/library_image_viewer.dart";
import "../widgets/library_memory_controls.dart";
import "../widgets/library_viewer_filmstrip.dart";
import "../widgets/library_viewer_gallery_viewport.dart";
import "../widgets/library_viewer_organization_controls.dart";
import "../widgets/library_viewer_transition.dart";
import "../widgets/library_workbench.dart";
import "../widgets/library_workbench_albums.dart";
import "../widgets/library_workbench_gallery.dart";
import "../widgets/library_workbench_sources.dart";
import "library_duplicates_page.dart";
import "library_file_history_page.dart";

class UnifiedLibraryScreen extends ConsumerStatefulWidget {
  const UnifiedLibraryScreen({super.key});

  @override
  ConsumerState<UnifiedLibraryScreen> createState() =>
      _UnifiedLibraryScreenState();
}

class _UnifiedLibraryScreenState extends ConsumerState<UnifiedLibraryScreen>
    implements LibraryReviewSurface {
  late final LibraryController _libraryController;
  late final LibraryOrganizationMode _review;
  late final LibraryBrowseWorkspaces _browseWorkspaces;
  late final LibraryOrganizationPublication _organizationPublication;
  late final LibraryOrganizationProjectionRegistration _organizationProjection;
  late final LibraryWorkbenchNotifications _feedback;
  late final LibrarySourceActions _sources;
  late final LibrarySearch _search;
  late final LibraryWorkbenchQueries _queries;
  late final LibraryAlbumDestinations _albums;
  late final LibraryViewerSession _viewer;
  late final LibraryWorkbenchViewer _photos;
  late final LibraryGalleryGeometry _geometry;
  late final LibraryWorkbenchSelection _selection;
  late final _galleryChanges = Listenable.merge([_geometry, _selection]);
  final _titles = LibraryWorkbenchAlbumTitles();
  final _filmstripPosition = LibraryFilmstripPosition();
  bool _isSidebarResizing = false;
  bool _isDisposing = false;

  bool get _allowMerge =>
      ref
          .read(libraryAnalysisSettingsProvider)
          ?.isActive(LibraryAnalysisFeature.exact) ??
      true;

  LibraryWorkspace get _destination =>
      ref.read(libraryWorkbenchControllerProvider);

  @override
  void initState() {
    super.initState();
    _libraryController = ref.read(libraryControllerProvider.notifier);
    final preferences = ref.read(initialLibraryViewPreferencesProvider);
    _selection = LibraryWorkbenchSelection(library);
    _review = LibraryOrganizationMode(ref.read(libraryReviewProvider), this)
      ..addListener(_handleViewerChanged);
    _browseWorkspaces = LibraryBrowseWorkspaces(
      surface: this,
      review: _review,
      quality: ref.read(libraryQualityIndexProvider),
      readLocaleName: () => context.l10n.localeName,
      prepareNavigation: (workspace) => _queries.prepareNavigation(workspace),
      cancelPendingRead: _libraryController.supersedeQueryRequests,
      publish: (destination) {
        if (_destination != destination &&
            _destination.isBrowsing &&
            destination.isBrowsing &&
            !AmeMotion.disabledOf(context)) {
          _geometry.handoff.begin();
        }
        ref
            .read(libraryWorkbenchControllerProvider.notifier)
            .select(destination);
      },
    );
    _feedback = LibraryWorkbenchNotifications(
      notifications: ref.read(ameNotificationControllerProvider.notifier),
      controller: _libraryController,
      synchronization: ref.read(librarySynchronizationProvider),
    );
    _sources = LibrarySourceActions(ref, _libraryController, _feedback);
    _viewer = LibraryViewerSession(
      readLibrary: () => library,
      loadPrevious: () => _geometry.feedback.loadPreviousForViewer(),
      loadNext: _libraryController.loadNextPage,
      catalog: ref.read(libraryCatalogProvider),
      onPreviewDemand: _libraryController.updateViewerPreviewDemand,
      onNavigationError: (error) =>
          _feedback.failure(AmeLabel.changePhotoFailed, error),
    )..addListener(_handleViewerChanged);
    _geometry = LibraryGalleryGeometry(
      controller: _libraryController,
      readState: () => library,
      viewer: _viewer,
      filmstrip: _filmstripPosition,
      preferences: preferences,
    );
    _photos = LibraryWorkbenchViewer(
      ref: ref,
      session: _viewer,
      review: _review,
      geometry: _geometry,
      feedback: _feedback,
    );
    _search = LibrarySearch(
      text: TextEditingController(text: library.query.searchText),
      readQuery: () => library.query,
      publish: (query, {required preservePosition}) =>
          _queries.publishSearch(query, preservePosition: preservePosition),
      supersedePublication: _libraryController.supersedeQueryRequests,
      allowContent: () => !_review.isActive,
      onFailure: _feedback.searchNotifications.setFailure,
      initialMode: preferences.searchMode,
      onModeChanged: (_) => unawaited(_queries.persist()),
      service: ref.read(librarySemanticSearchProvider),
    )..addListener(_handleViewerChanged);
    _queries = LibraryWorkbenchQueries(
      workspaces: _browseWorkspaces,
      geometry: _geometry,
      search: _search,
      canMerge: () => _allowMerge,
      preferenceStore: () => ref.read(libraryViewPreferenceStoreProvider),
      onPreferenceError: (error) =>
          _feedback.failure(AmeLabel.saveGallerySettingsFailed, error),
      preferred: preferences.duplicateMode,
    );
    _organizationPublication = ref.read(libraryOrganizationPublicationProvider);
    _organizationProjection = _organizationPublication.attach(_queries);
    _albums = LibraryAlbumDestinations(
      workspaces: _browseWorkspaces,
      canNavigate: () => mounted && _viewer.assetId == null,
      readMemories: () => ref.read(memoryCollectionProvider),
      search: _search,
      publish: _queries.apply,
      open: _photos.open,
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
    _queries.dispose();
    _geometry.dispose();
    _feedback.dispose();
    _viewer.removeListener(_handleViewerChanged);
    _review.removeListener(_handleViewerChanged);
    _selection.dispose();
    _browseWorkspaces.dispose();
    _review.dispose();
    _viewer.dispose();
    _search.removeListener(_handleViewerChanged);
    _search.dispose();
    _search.text.dispose();
    super.dispose();
  }

  void _handleNotificationAction(AmeNotificationEntry notification) {
    _feedback.handle(
      context,
      ref,
      notification,
      search: _search,
      workspaces: _browseWorkspaces,
      updateRoots: _sources.chooseRootsToUpdate,
    );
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

  void _observePublications() {
    observeLibraryAnalysis(
      ref,
      workspaces: _browseWorkspaces,
      preferred: _queries.preferredDuplicateMode,
      search: _search,
      publish: _queries.apply,
    );
    ref.listen(libraryConflictStatusProvider, (_, next) {
      final status = next.asData?.value;
      if (status != null) _feedback.conflicts.accept(status);
    });
    ref.listen(
      libraryControllerProvider.select((state) => state.catalogRevision),
      (_, _) {
        _feedback.refresh.publicationChanged();
        unawaited(_review.refreshContinuation());
      },
    );
    ref.listen(
      libraryControllerProvider.select(
        (state) => (
          sequence: state.rootRemovalCompletionSequence,
          rootId: state.completedRemovalRootId,
        ),
      ),
      (_, next) {
        if (next.rootId case final rootId?) {
          unawaited(_browseWorkspaces.retireRoot(rootId));
        }
      },
    );
    final motionDisabled = AmeMotion.disabledOf(context);
    ref.listen(libraryControllerProvider.select((state) => state.query), (
      previous,
      next,
    ) {
      if (previous == null ||
          motionDisabled ||
          _browseWorkspaces.pendingQuery != null) {
        return;
      }
      if (changesWorkspacePage(_destination, previous, next)) {
        _geometry.handoff.begin();
      }
    });
    ref.listen(
      libraryControllerProvider.select(librarySelectionScope),
      (_, next) => _selection.observe(next),
    );
  }

  @override
  Widget build(BuildContext context) {
    _observePublications();
    final state = ref.watch(libraryBrowseFrameProvider);
    final workspace = ref.watch(libraryWorkbenchControllerProvider);
    _geometry.dimensions.synchronizeContext(
      state.catalogRevision,
      state.queryId,
    );
    final viewerCatalogAsset = _viewer.retainedAsset;
    return CallbackShortcuts(
      bindings:
          viewerCatalogAsset == null &&
              _browseWorkspaces.pendingQuery == null &&
              workspace.isBrowsing &&
              (workspace != LibraryWorkspace.albums ||
                  LibraryAlbumDestinations.hasPhotos(state.query))
          ? {
              const SingleActivator(
                LogicalKeyboardKey.keyA,
                control: true,
              ): () =>
                  _selection.selectAll(state),
              const SingleActivator(LogicalKeyboardKey.escape):
                  _cancelCurrentMode,
              const SingleActivator(LogicalKeyboardKey.keyD, control: true):
                  _selection.clear,
            }
          : {
              const SingleActivator(LogicalKeyboardKey.escape):
                  _cancelCurrentMode,
            },
      child: Focus(
        focusNode: _selection.focus,
        autofocus: true,
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          body: Stack(
            children: [
              LibraryViewerTransition(
                gallery: LibraryViewerGalleryViewport(
                  isViewerOpen: viewerCatalogAsset != null,
                  child: _buildLibrary(state, workspace),
                ),
                viewer: viewerCatalogAsset == null
                    ? null
                    : _buildViewer(state, viewerCatalogAsset),
              ),
              if (viewerCatalogAsset == null)
                LibraryBottomFeedback(
                  onRetryPrimary: _sources.retry,
                  onNotificationAction: _handleNotificationAction,
                  onNotificationAcknowledged: (notification) => unawaited(
                    _feedback.searchNotifications.acknowledge(
                      notification,
                      _search,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLibrary(LibraryState published, LibraryWorkspace workspace) {
    final state = _browseWorkspaces.presentGallery(published);
    final awaitingWorkspace = _browseWorkspaces.pendingQuery != null;
    final quality = ref.watch(libraryQualityIndexProvider);
    final navigation = LibraryBrowseAdmission(published);
    final tools = LibraryOrganizeTools(
      navigation: _browseWorkspaces,
      canBrowse: LibraryBrowseAdmission(state).canBrowse && !_review.busy,
      canNavigate: navigation.canChangeScope,
      quality: quality,
    );
    return LibraryWorkbench(
      reviewNavigation: LibraryOrganizeSidebar(
        view: null,
        tools: tools,
        onViewChanged: _browseWorkspaces.showGroupList,
      ),
      globalBarBuilder: (width) => Consumer(
        builder: (context, ref, _) => LibraryGlobalBar(
          sidebarWidth: width,
          isSearchEnabled:
              workspace.isBrowsing &&
              workspace != LibraryWorkspace.quality &&
              (workspace != LibraryWorkspace.albums ||
                  LibraryAlbumDestinations.hasPhotos(state.query)) &&
              navigation.canChangeScope,
          isSearchSuspended: awaitingWorkspace,
          searchController: _search.text,
          discovery: _search,
          notifications: ref.watch(ameNotificationControllerProvider),
          onNotificationsOpened: _feedback.notifications.markAllRead,
          onNotificationSelected: _showNotificationDetails,
        ),
      ),
      onWorkspaceSelected: (workspace) =>
          unawaited(_browseWorkspaces.select(workspace)),
      albumsNavigationBuilder: (width) => LibraryWorkbenchAlbums(
        width: width,
        active: workspace == LibraryWorkspace.albums,
        state: state,
        awaitingWorkspace: awaitingWorkspace,
        albums: _albums,
        titles: _titles,
        queries: _queries,
      ),
      navigationBuilder: (width) => LibraryWorkbenchSources(
        width: width,
        workspace: workspace,
        state: state,
        awaitingWorkspace: awaitingWorkspace,
        queries: _queries,
        actions: _sources,
      ),
      galleryBuilder: (context) => ListenableBuilder(
        listenable: _galleryChanges,
        builder: (context, _) => LibraryWorkbenchGallery(
          published: published,
          state: state,
          workspace: workspace,
          awaitingWorkspace: awaitingWorkspace,
          queries: _queries,
          selection: _selection,
          viewer: _photos,
          albums: _albums,
          titles: _titles,
          tools: tools,
          fileHistory: const LibraryFileHistoryPage(),
          isSidebarResizing: _isSidebarResizing,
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
      onPreferenceError: _feedback.failure,
    );
  }

  Widget _buildViewer(LibraryState state, LibraryAsset viewerCatalogAsset) {
    final controller = _libraryController;
    final preferences = ref.watch(
      amePreferencesControllerProvider.select(
        (value) =>
            (wheel: value.viewerWheelBehavior, open: value.viewerOpenBehavior),
      ),
    );
    final count = libraryResultCount(state);
    final viewerNavigation = _viewer.navigation(count);
    return StreamBuilder<void>(
      stream: controller.watchPreview(viewerCatalogAsset.locationId),
      builder: (context, snapshot) {
        final viewerAsset = controller.resolvePreview(viewerCatalogAsset);
        return LibraryImageViewer(
          asset: viewerAsset,
          imageTextQuery: state.query.metadataFilter.imageText,
          canDelete: !_review.busy,
          organizationActions: LibraryViewerOrganizationControls(
            query: state.query,
            collectionActions:
                state.query.collection is LibraryOnThisDayCollection
                ? LibraryMemoryControls(
                    session: _viewer,
                    count: count,
                    onHide: () => _hideMemory(viewerAsset),
                  )
                : null,
            target: LibraryOrganizationTarget.fromAsset(viewerAsset),
            mode: _review,
          ),
          operationNotice: LibraryViewerOrganizationNotice(mode: _review),
          sourceNotice: _viewer.sourceNotice,
          opening: _viewer.opening,
          onReloadSource: _photos.reload,
          filmstrip: LibraryViewerFilmstrip(
            position: _filmstripPosition,
            onScrollActivityChanged: _geometry.scrollActivityChanged,
            selection: viewerAsset,
            onSelected: _photos.open,
            loadPrevious: _geometry.feedback.loadPreviousForViewer,
          ),
          wheelBehavior: preferences.wheel,
          openBehavior: preferences.open,
          position: viewerNavigation.position,
          totalItems: count,
          onPrevious: viewerNavigation.canPrevious && !_review.busy
              ? () =>
                    unawaited(_photos.navigate(LibraryViewerDirection.previous))
              : null,
          onNext: viewerNavigation.canNext && !_review.busy
              ? () => unawaited(_photos.navigate(LibraryViewerDirection.next))
              : null,
          onBack: _photos.close,
          onInformation: () => _photos.showInformation(viewerAsset),
          onCopyPath: () => _photos.copyPath(viewerAsset),
          onRevealFile: () => _photos.reveal(viewerAsset),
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
    selection: _selection.current,
    isSelecting: _selection.isSelecting,
    position: _geometry.capture(library),
  );

  @override
  Future<bool> showReviewQuery(
    LibraryGalleryQuery query, {
    LibraryOrganizationTarget? target,
    LibraryGalleryVisiblePosition? position,
  }) => _queries.showReviewQuery(query, target: target, position: position);

  @override
  void restoreReviewBrowse(LibraryReviewBrowseState saved) {
    if (mounted) {
      _selection.restore(saved.selection, selecting: saved.isSelecting);
    }
  }

  @override
  void openReviewImage(LibraryAsset asset) => _viewer.open(asset);

  @override
  void closeReviewImage() => _photos.close();

  Future<void> _hideMemory(LibraryAsset asset) async {
    final selection = _viewer.selection;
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
        _feedback.failure(AmeLabel.saveGallerySettingsFailed, error);
      }
      return;
    }
    if (!mounted ||
        !identical(_viewer.selection, selection) ||
        _viewer.assetId != asset.assetId) {
      return;
    }
    _photos.close();
    final current = library.query.collection;
    if (current is LibraryOnThisDayCollection) {
      final year = libraryResultCount(library) > 1 ? current.year : null;
      await _albums.showMemories(
        ref.read(memoryCollectionProvider).forYear(year),
      );
    }
  }

  void _cancelCurrentMode() {
    if (_viewer.assetId != null) {
      _photos.close();
      return;
    }
    if (_destination.isBrowsing &&
        _browseWorkspaces.pendingQuery == null &&
        _selection.isSelecting) {
      _selection.clear();
      return;
    }
    if (_destination == LibraryWorkspace.albums) {
      final back = _albums.backAction(library.query);
      if (back != null) {
        back();
        return;
      }
    }
    if (_destination != LibraryWorkspace.gallery) {
      unawaited(_browseWorkspaces.select(LibraryWorkspace.gallery));
    }
  }
}
