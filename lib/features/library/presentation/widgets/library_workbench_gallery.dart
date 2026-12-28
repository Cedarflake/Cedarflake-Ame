import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../application/library_browse_admission.dart";
import "../../application/library_layout_manifest_catalog.dart";
import "../../application/library_people.dart";
import "../../application/library_places.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/gallery_layout_manifest.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../coordination/library_album_destinations.dart";
import "../coordination/library_organize_tools.dart";
import "../coordination/library_workbench_queries.dart";
import "../coordination/library_workbench_selection.dart";
import "../coordination/library_workbench_viewer.dart";
import "../coordination/library_workspace_result_handoff.dart";
import "library_albums_sidebar.dart";
import "library_gallery_activity.dart";
import "library_gallery_viewport.dart";
import "library_memory_album.dart";
import "library_people_album.dart";
import "library_places_album.dart";
import "library_quality_page.dart";
import "library_query_failure_banner.dart";
import "library_review_mode_notice.dart";
import "library_sidebar_content.dart";
import "library_workbench_albums.dart";
import "library_workbench_canvas.dart";
import "library_workbench_header.dart";
import "library_workspace_result_transition.dart";

class LibraryWorkbenchGallery extends ConsumerWidget {
  const LibraryWorkbenchGallery({
    required this.published,
    required this.state,
    required this.workspace,
    required this.awaitingWorkspace,
    required this.queries,
    required this.selection,
    required this.viewer,
    required this.albums,
    required this.titles,
    required this.tools,
    required this.fileHistory,
    required this.isSidebarResizing,
    super.key,
  });

  final LibraryState published;
  final LibraryState state;
  final LibraryWorkspace workspace;
  final bool awaitingWorkspace;
  final LibraryWorkbenchQueries queries;
  final LibraryWorkbenchSelection selection;
  final LibraryWorkbenchViewer viewer;
  final LibraryAlbumDestinations albums;
  final LibraryWorkbenchAlbumTitles titles;
  final LibraryOrganizeTools tools;
  final Widget fileHistory;
  final bool isSidebarResizing;

  LibraryGalleryLayoutManifest? _manifest(WidgetRef ref) {
    final state = published;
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
    return baseLayoutManifest == null
        ? null
        : queries.geometry.dimensions.manifestWithUpdates(baseLayoutManifest);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutManifest = _manifest(ref);
    final places = ref.watch(libraryPlacesProvider);
    final people = ref.watch(libraryPeopleProvider);
    final quality = tools.quality;
    final checkingQuality =
        workspace == LibraryWorkspace.quality && quality != null;
    final collection = state.query.collection;
    final review = tools.navigation.review;
    final hasPresentation = hasWorkspacePresentation(workspace, state);
    return LibraryGalleryActivity(
      controller: queries.geometry.controller,
      child: LibraryWorkspaceResultTransition(
        destination: workspace,
        handoff: queries.geometry.handoff,
        hasResults: hasPresentation,
        // The handoff retires outgoing controls. Incoming controls accept
        // input even in the first transparent frames of their entry.
        builder: (context, resultOpacity) {
          if (workspace == LibraryWorkspace.fileHistory) {
            return FadeTransition(
              key: const Key("library-file-history-page-transition"),
              opacity: resultOpacity,
              alwaysIncludeSemantics: true,
              child: fileHistory,
            );
          }
          final failure = switch (state.queryActivity) {
            LibraryQueryFailed failure => LibraryQueryFailureBanner(
              onRetry: !LibraryBrowseAdmission(state).canBrowse
                  ? null
                  : () => unawaited(queries.retry(failure.requestedQuery)),
            ),
            _ => null,
          };
          if (workspace == LibraryWorkspace.albums &&
              collection is LibraryAllCollection) {
            return FadeTransition(
              key: const Key("library-albums-landing-page-transition"),
              opacity: resultOpacity,
              alwaysIncludeSemantics: true,
              child: LibrarySidebarContent(
                alignment: Alignment.topCenter,
                child: failure == null
                    ? LibraryAlbumsLanding(isLoading: state.isRefreshingQuery)
                    : Align(alignment: Alignment.topCenter, child: failure),
              ),
            );
          }
          final memoryPage =
              collection is LibraryOnThisDayCollection &&
              collection.year == null &&
              workspace == LibraryWorkspace.albums &&
              !awaitingWorkspace;
          final showingPeople =
              collection is LibraryPeopleScope &&
              people != null &&
              workspace == LibraryWorkspace.albums &&
              !awaitingWorkspace;
          final showingPlaces =
              collection is LibraryPlacesCollection &&
              places != null &&
              workspace == LibraryWorkspace.albums &&
              !awaitingWorkspace;
          final fullPageTransition =
              checkingQuality || memoryPage || showingPeople || showingPlaces;
          final galleryOpacity = fullPageTransition
              ? const AlwaysStoppedAnimation<double>(1)
              : resultOpacity;
          final gallery = LibraryGalleryViewport(
            header: LibraryWorkbenchHeader(
              state: state,
              workspace: workspace,
              awaitingWorkspace: awaitingWorkspace,
              showingPeople: showingPeople,
              opacity: galleryOpacity,
              queries: queries,
              albums: albums,
              titles: titles,
              selection: selection,
              tools: tools,
            ),
            failure: failure,
            notice: workspace == LibraryWorkspace.review
                ? LibraryReviewModeNotice(mode: review)
                : null,
            isEmpty: state.assets.isEmpty,
            hasPublishedResults: state.catalogRevision != null,
            isLoading:
                review.busy ||
                (state.assets.isEmpty &&
                    (state.status == LibraryStatus.refreshing ||
                        state.isLoadingTimeline)) ||
                state.isRefreshingQuery ||
                state.isLoadingPage ||
                state.isLoadingPreviousPage ||
                state.timeRead == LibraryTimeRead.seek ||
                state.isLoadingVisibleRange,
            body: ExcludeFocus(
              excluding: awaitingWorkspace,
              child: IgnorePointer(
                ignoring: awaitingWorkspace,
                child: FadeTransition(
                  opacity: galleryOpacity,
                  alwaysIncludeSemantics: hasPresentation && !awaitingWorkspace,
                  child: state.catalogRevision != null || !awaitingWorkspace
                      ? LibraryWorkbenchCanvas(
                          state: state,
                          workspace: workspace,
                          queries: queries,
                          selection: selection,
                          viewer: viewer,
                          layoutManifest: layoutManifest,
                          isSidebarResizing: isSidebarResizing,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          );
          if (checkingQuality) {
            return FadeTransition(
              key: const Key("quality-page-transition"),
              opacity: resultOpacity,
              alwaysIncludeSemantics: true,
              child: LibraryQualityPage(
                index: quality,
                gallery: gallery,
                query: state.query,
                revision: state.catalogRevision,
                locked:
                    awaitingWorkspace ||
                    selection.isSelecting ||
                    viewer.isOpen ||
                    !tools.canBrowse,
                onRefresh: (change, {required stillWanted}) =>
                    queries.geometry.controller.followResults(
                      change,
                      stillWanted: () =>
                          context.mounted &&
                          tools.navigation.selected ==
                              LibraryWorkspace.quality &&
                          tools.navigation.pendingQuery == null &&
                          !selection.isSelecting &&
                          !viewer.isOpen &&
                          stillWanted(),
                    ),
                onChanged: (query) {
                  if (!context.mounted ||
                      tools.navigation.selected != LibraryWorkspace.quality ||
                      tools.navigation.pendingQuery != null ||
                      tools.navigation.surface.library.query != state.query) {
                    return;
                  }
                  final same =
                      state.query.metadataFilter.quality?.issue ==
                      query.metadataFilter.quality?.issue;
                  unawaited(
                    queries.apply(query, preserveGalleryPosition: same),
                  );
                },
              ),
            );
          }
          if (memoryPage) {
            return FadeTransition(
              key: const Key("memory-page-transition"),
              opacity: resultOpacity,
              alwaysIncludeSemantics: true,
              child: LibraryMemoryAlbum(
                state: state,
                collection: collection,
                failure: gallery.failure,
                onOpen: albums.showMemories,
              ),
            );
          }
          if (showingPeople) {
            return FadeTransition(
              key: const Key("people-page-transition"),
              opacity: resultOpacity,
              alwaysIncludeSemantics: true,
              child: LibraryPeopleAlbum(
                people: people,
                collection: collection,
                header: gallery.header,
                gallery: gallery.contentWithoutHeader,
                failure: gallery.failure,
                selecting: selection.isSelecting || viewer.isOpen,
                onSelect: albums.showPeople,
              ),
            );
          }
          if (collection is! LibraryPlacesCollection ||
              places == null ||
              workspace != LibraryWorkspace.albums ||
              awaitingWorkspace) {
            return gallery;
          }
          return FadeTransition(
            key: const Key("places-page-transition"),
            opacity: resultOpacity,
            alwaysIncludeSemantics: true,
            child: LibraryPlacesAlbum(
              places: places,
              query: state.query,
              gallery: gallery,
              failure: gallery.failure,
              onChanged: albums.choosePlace,
            ),
          );
        },
      ),
    );
  }
}
