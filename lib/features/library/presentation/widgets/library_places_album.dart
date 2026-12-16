import "dart:math" as math;

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../application/library_places.dart";
import "../../domain/library_models.dart";
import "../../domain/library_place.dart";
import "library_collection_navigation.dart";
import "library_gallery_message.dart";
import "library_photo_index_controls.dart";
import "library_place_overview.dart";
import "library_sidebar_content.dart";
import "library_workbench_metrics.dart";

class LibraryPlacesNavigation extends StatelessWidget {
  const LibraryPlacesNavigation({
    required this.selected,
    required this.onTap,
    super.key,
  });

  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => LibraryCollectionTile(
    tileKey: const Key("library-sidebar-places"),
    label: context.l10n.placeTitle,
    icon: Symbols.location_on_rounded,
    selected: selected,
    onTap: onTap,
  );
}

/// The map selects a scope. The ordinary gallery still owns the wall and viewer.
class LibraryPlacesAlbum extends StatelessWidget {
  const LibraryPlacesAlbum({
    required this.places,
    required this.query,
    required this.gallery,
    required this.failure,
    required this.onChanged,
    super.key,
  });

  final LibraryPlaces places;
  final LibraryGalleryQuery query;
  final Widget gallery;
  final Widget? failure;
  final ValueChanged<LibraryGalleryQuery> onChanged;

  void _choose(LibraryPlaceFilter? filter) {
    if (query.metadataFilter.place == filter) return;
    onChanged(
      query.copyWith(
        metadataFilter: query.metadataFilter.copyWith(
          place: filter,
          clearPlace: filter == null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LibraryPlaceOverview(
    places: places,
    selection: query.metadataFilter.place?.area,
    onSelected: _choose,
    builder: (context, overview) {
      final strings = context.l10n;
      final index = places.index;
      final presentation = LibraryIndexPresentation(
        index: index,
        labels: overview.labels,
        ready: overview.ready,
        onCleared: () => _choose(null),
      );
      final actions = [...presentation.actions(context), ?overview.retry];
      if (!overview.hasGroups) {
        final title =
            overview.error ??
            (overview.missing ? strings.placeMissing : strings.placeTitle);
        return LibrarySidebarContent(
          alignment: Alignment.topCenter,
          child: LibraryGalleryMessage(
            icon: Symbols.location_on_rounded,
            title: title,
            action: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                if (!overview.ready || overview.reading)
                  const AmeCircularProgress()
                else if (!overview.missing && overview.error == null)
                  DefaultTextStyle.merge(
                    textAlign: TextAlign.center,
                    child: presentation.progress(context),
                  ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: actions,
                ),
              ],
            ),
          ),
        );
      }

      final theme = Theme.of(context);
      final showing =
          query.metadataFilter.place?.area.id == overview.selectedId &&
          overview.selectedId != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LibrarySidebarLeading(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                LibraryWorkbenchMetrics.galleryHeadingInset,
                12,
                18,
                8,
              ),
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Text(
                    strings.placeTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: ameFontWeightRegular,
                    ),
                  ),
                  Wrap(spacing: 8, children: actions),
                ],
              ),
            ),
          ),
          if (overview.error case final error?)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LibraryWorkbenchMetrics.galleryHeadingInset,
              ),
              child: Text(
                error,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          if (index.status.active)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 8),
              child: presentation.progress(context),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, space) {
                final wide = space.maxWidth >= 608;
                final preferred = wide
                    ? math.min(
                        (space.maxWidth - 326) / 2,
                        space.maxHeight * .45,
                      )
                    : math.min(
                        (space.maxWidth - 48) / 2 + 116,
                        space.maxHeight * .56,
                      );
                final height = math.min(
                  math.max(0.0, space.maxHeight - 190),
                  math.max(wide ? 164.0 : 236.0, preferred),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: overview.panel(wide: wide, height: height),
                    ),
                    Expanded(
                      child: showing
                          ? gallery
                          : failure ??
                                const Center(child: AmeCircularProgress()),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    },
  );
}
