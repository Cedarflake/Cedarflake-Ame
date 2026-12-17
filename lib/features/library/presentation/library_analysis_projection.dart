import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../application/library_analysis_refresh.dart";
import "../application/library_analysis_settings.dart";
import "../application/library_classification_settings.dart";
import "../application/library_index_filters.dart";
import "../application/library_people.dart";
import "../application/library_photo_index_controller.dart";
import "../application/library_places.dart";
import "../application/library_query_update.dart";
import "../domain/library_analysis_settings.dart";
import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";
import "coordination/library_browse_workspaces.dart";
import "coordination/library_search.dart";

/// Applies changes to both the visible query and the scopes saved for other destinations.
void observeLibraryAnalysis(
  WidgetRef ref, {
  required LibraryBrowseWorkspaces workspaces,
  required LibraryGalleryDuplicateMode preferred,
  required LibrarySearch search,
  required Future<LibraryQueryUpdateOutcome> Function(
    LibraryGalleryQuery, {
    required bool forceRefresh,
    required bool preserveGalleryPosition,
  })
  publish,
}) {
  ref.watch(libraryAnalysisEventProvider);
  ref.listen(libraryAnalysisEventProvider, (_, event) {
    if (event == null) return;
    final update = LibraryAnalysisRefresh(event, preferred);
    final current = workspaces.surface.library.query;
    final query = workspaces.updateScopes(update.apply);
    if (event.feature == LibraryAnalysisFeature.smart) {
      ref.invalidate(libraryClassificationNavigationProvider);
      ref.invalidate(libraryClassificationSettingsProvider);
    }
    if (event.feature == LibraryAnalysisFeature.search &&
        event.change == LibraryAnalysisChange.clear) {
      search.adopt(query);
    }
    if (query != current || update.refreshes(current)) {
      unawaited(
        publish(query, forceRefresh: true, preserveGalleryPosition: true),
      );
    }
  });
  for (final index in [
    ?ref.watch(libraryTextIndexProvider),
    ?ref.watch(libraryQualityIndexProvider),
    ?ref.watch(libraryPlacesProvider)?.index,
    ?ref.watch(libraryPeopleProvider)?.index,
  ]) {
    ref.listen(libraryIndexErasedProvider(index), (previous, next) {
      if (previous == null || previous == next) return;

      final current = workspaces.surface.library.query;
      final LibraryGalleryQuery query;
      if (index.kind == LibraryPhotoIndex.people) {
        workspaces.forgetPeople();
        if (current.collection is! LibraryPersonCollection) return;
        query = LibraryGalleryQuery(
          collection: const LibraryPeopleCollection(),
          duplicateMode: current.duplicateMode,
        );
      } else {
        query = workspaces.forgetIndex(index.kind);
      }
      if (query != current) {
        unawaited(
          publish(query, preserveGalleryPosition: false, forceRefresh: false),
        );
      }
    });
  }
}
