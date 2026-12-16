import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../application/library_places.dart";
import "../../domain/library_metadata_filter.dart";
import "library_photo_index_controls.dart";
import "library_place_overview.dart";

Future<LibraryMetadataFilter?> showLibraryPlaces(
  BuildContext context,
  LibraryPlaces places, {
  LibraryMetadataFilter? filter,
}) => showDialog<LibraryMetadataFilter>(
  context: context,
  builder: (_) => LibraryPlaceOverview(
    places: places,
    selection: filter?.place?.area,
    builder: (context, overview) {
      final strings = context.l10n;
      final selected = overview.selection;
      final wide =
          MediaQuery.sizeOf(context).width >= 960 &&
          MediaQuery.textScalerOf(context).scale(14) <= 19;
      return LibraryPhotoIndexControls(
        title: strings.placeTitle,
        contentWidth: !overview.hasGroups
            ? 440
            : wide
            ? 820
            : 512,
        index: places.index,
        ready: overview.ready,
        labels: overview.labels,
        onCleared: () {
          if (filter != null && filter.place != null) {
            Navigator.pop(context, filter.copyWith(clearPlace: true));
          }
        },
        error: overview.error,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.close),
          ),
          if (filter != null && overview.hasGroups)
            FilledButton(
              key: const Key("place-apply"),
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(
                      context,
                      filter.copyWith(place: selected),
                    ),
              child: Text(strings.apply),
            ),
        ],
        children: [
          if (overview.retry case final retry?)
            Align(alignment: AlignmentDirectional.centerStart, child: retry),
          if (overview.hasGroups) ...[
            Text(
              strings.placeOverview,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            overview.panel(wide: wide),
            if (filter != null)
              Text(
                strings.placeChoose,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
          if (overview.reading) const AmeLinearProgress(),
          if (overview.missing) Text(strings.placeMissing),
        ],
      );
    },
  ),
);
