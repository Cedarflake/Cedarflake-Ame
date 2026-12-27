import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_album_pages.dart";
import "../../application/library_browse_admission.dart";
import "../../application/library_classification_settings.dart";
import "../../application/library_people.dart";
import "../../application/library_places.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../coordination/library_album_destinations.dart";
import "../coordination/library_workbench_queries.dart";
import "../library_album_heading.dart";
import "../library_gallery_title.dart";
import "library_album_navigation.dart";
import "library_albums_sidebar.dart";
import "library_collection_navigation.dart";
import "library_memory_navigation.dart";
import "library_people_navigation.dart";
import "library_places_album.dart";
import "library_rule_navigation.dart";
import "library_smart_album_navigation.dart";

/// Retains the clicked album's name while the heading loads current metadata.
class LibraryWorkbenchAlbumTitles {
  final manual = LibraryAlbumHeading();
  final smart = LibrarySmartAlbumHeading();

  String resolve(BuildContext context, WidgetRef ref, LibraryState state) {
    final collection = state.query.collection;
    final albumName = collection is LibraryAlbumCollection
        ? manual.resolve(
            collection.albumId,
            ref.watch(libraryAlbumProvider(collection.albumId)),
          )
        : null;
    final categoryName = collection is LibrarySmartAlbumCollection
        ? smart.resolve(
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
    return libraryGalleryTitle(
      context.l10n,
      state,
      albumName: albumName,
      personName: personName,
      categoryName: categoryName,
    );
  }
}

class LibraryWorkbenchAlbums extends ConsumerWidget {
  const LibraryWorkbenchAlbums({
    required this.width,
    required this.active,
    required this.state,
    required this.awaitingWorkspace,
    required this.albums,
    required this.titles,
    required this.queries,
    super.key,
  });

  final double width;
  final bool active;
  final LibraryState state;
  final bool awaitingWorkspace;
  final LibraryAlbumDestinations albums;
  final LibraryWorkbenchAlbumTitles titles;
  final LibraryWorkbenchQueries queries;

  void _select(LibraryGalleryCollection collection) {
    final query = state.query.copyWith(
      collection: collection,
      rootId: null,
      folderRelativePath: null,
    );
    unawaited(queries.apply(query, preserveGalleryPosition: false));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = state.query.collection;
    final enabled =
        !awaitingWorkspace && LibraryBrowseAdmission(state).canBrowse;
    final places = ref.watch(libraryPlacesProvider);
    return LibraryAlbumsSidebar(
      width: width,
      child: LibraryAlbumNavigation(
        isActive: active,
        collection: collection,
        enabled: enabled,
        onSelect: (album) {
          titles.manual.select(album);
          _select(LibraryGalleryCollection.album(album.id));
        },
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LibraryCollectionNavigation(
              collection: collection,
              isCompact: false,
              onFavorites: enabled
                  ? () => _select(const LibraryGalleryCollection.favorites())
                  : null,
            ),
            if (active) ...[
              LibraryMemoryNavigation(
                collection: collection,
                enabled: enabled,
                onSelect: albums.showMemories,
              ),
              LibraryPeopleNavigation(
                collection: collection,
                enabled: enabled,
                onSelect: () {
                  if (collection is! LibraryPeopleScope) {
                    albums.showPeople(const LibraryPeopleCollection());
                  }
                },
              ),
              LibraryPlacesNavigation(
                selected: collection is LibraryPlacesCollection,
                onTap: places != null && enabled ? albums.showPlaces : null,
              ),
            ],
          ],
        ),
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (active)
              LibraryRuleNavigation(
                search: queries.search,
                collection: collection,
                enabled: enabled,
              ),
            LibrarySmartAlbumNavigation(
              collection: collection,
              enabled: enabled,
              onSelect: (category) {
                titles.smart.select(category);
                _select(
                  LibraryGalleryCollection.smartAlbum(categoryId: category.id),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
