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
  required LibraryMetadataFilter filter,
}) => showDialog<LibraryMetadataFilter>(
  context: context,
  builder: (_) => LibraryPlaceOverview(
    places: places,
    selection: filter.place?.area,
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
        reading: overview.reading,
        labels: overview.labels,
        error: overview.error,
        emptyMessage: strings.placeMissing,
        submit: overview.hasGroups
            ? FilledButton(
                key: const Key("place-apply"),
                onPressed: selected == null
                    ? null
                    : () => Navigator.pop(
                        context,
                        filter.copyWith(place: selected),
                      ),
                child: Text(strings.apply),
              )
            : null,
        children: [
          if (overview.retry case final retry?)
            Align(alignment: AlignmentDirectional.centerStart, child: retry),
          if (overview.hasGroups) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.placeOverview,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                AmeLoadingProgress(
                  active: overview.reading,
                  size: 20,
                  semanticsLabel: strings.placePreparing,
                ),
              ],
            ),
            overview.panel(wide: wide),
            Text(
              strings.placeChoose,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      );
    },
  ),
);
