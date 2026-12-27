import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_message_text.dart";
import "../../application/library_places.dart";
import "../../application/library_rule_albums.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../coordination/library_album_destinations.dart";
import "../coordination/library_organize_tools.dart";
import "../coordination/library_workbench_queries.dart";
import "../coordination/library_workbench_selection.dart";
import "../library_search_strings.dart";
import "library_gallery_filter.dart";
import "library_gallery_header.dart";
import "library_review_scope.dart";
import "library_review_toolbar.dart";
import "library_selection_actions.dart";
import "library_workbench_albums.dart";

class LibraryWorkbenchHeader extends ConsumerWidget {
  const LibraryWorkbenchHeader({
    required this.state,
    required this.workspace,
    required this.awaitingWorkspace,
    required this.showingPeople,
    required this.opacity,
    required this.queries,
    required this.albums,
    required this.titles,
    required this.selection,
    required this.tools,
    super.key,
  });

  final LibraryState state;
  final LibraryWorkspace workspace;
  final bool awaitingWorkspace;
  final bool showingPeople;
  final Animation<double> opacity;
  final LibraryWorkbenchQueries queries;
  final LibraryAlbumDestinations albums;
  final LibraryWorkbenchAlbumTitles titles;
  final LibraryWorkbenchSelection selection;
  final LibraryOrganizeTools tools;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = state.query;
    final collection = query.collection;
    final review = tools.navigation.review;
    final reviewing = review.isActive && !awaitingWorkspace;
    final checkingQuality =
        workspace == LibraryWorkspace.quality && tools.quality != null;
    final total = libraryResultCount(state);
    final emptyQuality = checkingQuality && total == 0;
    final galleryTitle = checkingQuality
        ? context.l10n.qualityTitle
        : titles.resolve(context, ref, state);
    final revision = state.catalogRevision;
    final submitted = selection.current;
    final scope = librarySelectionScope(state);
    final selectedCount = submitted.selectedCount(total);
    final semanticResults = query.semanticResults;
    final smartAlbum = collection is LibrarySmartAlbumCollection;
    return ExcludeFocus(
      excluding: awaitingWorkspace,
      child: IgnorePointer(
        ignoring: awaitingWorkspace,
        child: LibraryGalleryHeader(
          onBack: albums.backAction(query),
          hasPublishedResults: revision != null && !emptyQuality,
          resultOpacity: opacity,
          groupFilter: query.groupFilter,
          isReviewing: reviewing,
          reviewScope: workspace == LibraryWorkspace.review
              ? LibraryReviewScope(
                  label: galleryTitle,
                  query: query,
                  enabled: review.isActive && tools.canBrowse,
                  onChanged: (next) => unawaited(
                    queries.apply(next, preserveGalleryPosition: false),
                  ),
                )
              : null,
          reviewToolbar: reviewing
              ? LibraryReviewToolbar(
                  mode: review,
                  counts: state.organizationCounts,
                )
              : null,
          reviewCounts: reviewing ? state.organizationCounts : null,
          selectionToolbar: revision == null
              ? null
              : LibrarySelectionActions(
                  selection: submitted,
                  query: query,
                  catalogRevision: revision,
                  onCancel: selection.clear,
                  enabled: selectedCount > 0 && tools.canBrowse,
                  onCommitted: () => selection.committed(submitted, scope),
                ),
          filter: checkingQuality
              ? null
              : LibraryGalleryFilter(
                  canMergeDuplicates: queries.canMerge(),
                  qualityIndex: tools.quality,
                  places: collection is LibraryPlacesCollection
                      ? null
                      : ref.watch(libraryPlacesProvider),
                  search:
                      review.isActive ||
                          ref.watch(libraryRuleStoreProvider) == null
                      ? null
                      : queries.search,
                  scopeLabel: galleryTitle,
                  query: query,
                  onChanged: queries.changeFilter,
                ),
          galleryTitle: showingPeople && !selection.isSelecting
              ? context.l10n.peopleTitle
              : galleryTitle,
          headingLayout: showingPeople
              ? LibraryHeadingLayout.forPeople(query)
              : LibraryHeadingLayout.standard,
          semanticSummary: semanticResults == null
              ? null
              : LibrarySearchStrings.coverage(context.l10n, semanticResults),
          semanticNotice: semanticResults == null
              ? null
              : LibrarySearchStrings.notice(
                  semanticResults,
                )?.resolve(context.l10n),
          totalItems: smartAlbum || semanticResults != null
              ? total
              : state.timeline?.totalSourceItems ?? total,
          mergedItems:
              !smartAlbum &&
                  query.duplicateMode == LibraryGalleryDuplicateMode.merged
              ? state.timeline?.totalItems
              : null,
          selectedCount: selectedCount,
          isSelecting: selection.isSelecting && !awaitingWorkspace,
          layoutShape: queries.geometry.layoutShape,
          thumbnailSize: queries.geometry.thumbnailSize,
          sortKey: query.sortKey,
          sortDirection: query.sortDirection,
          onBeginSelection: emptyQuality ? null : selection.begin,
          onCancelSelection: selection.clear,
          onSelectAll: emptyQuality ? null : () => selection.selectAll(state),
          onLayoutShapeChanged: queries.changeLayoutShape,
          onThumbnailSizeChanged: queries.changeThumbnailSize,
          onSortKeyChanged: (key) => queries.changeSort(query.withSortKey(key)),
          onSortDirectionChanged: (direction) =>
              queries.changeSort(query.copyWith(sortDirection: direction)),
        ),
      ),
    );
  }
}
