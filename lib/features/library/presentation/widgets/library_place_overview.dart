import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../application/library_index_pages.dart";
import "../../application/library_places.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_place.dart";
import "../library_place_strings.dart";
import "library_album_cover.dart";
import "library_photo_index_controls.dart";
import "library_places_map.dart";
import "library_workbench_metrics.dart";

class LibraryPlaceOverview extends StatefulWidget {
  const LibraryPlaceOverview({
    required this.places,
    required this.builder,
    this.selection,
    this.onSelected,
    super.key,
  });

  final LibraryPlaces places;
  final LibraryPlace? selection;
  final ValueChanged<LibraryPlaceFilter>? onSelected;
  final Widget Function(BuildContext, LibraryPlaceOverviewState) builder;

  @override
  State<LibraryPlaceOverview> createState() => LibraryPlaceOverviewState();
}

class LibraryPlaceOverviewState extends State<LibraryPlaceOverview> {
  late LibraryIndexPages<LibraryPlacePage> _pages;
  late LibraryPlace? _selected = widget.selection;

  LibraryIndexPages<LibraryPlacePage> _connect() => LibraryIndexPages(
    index: widget.places.index,
    load: widget.places.page,
    onPage: (_, _, moved) {
      if (moved) _selected = null;
    },
    onClear: () => _selected = null,
  )..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void initState() {
    super.initState();
    _pages = _connect();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LibraryPlaceOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.places != oldWidget.places) {
      _pages.dispose();
      _pages = _connect();
      _selected = widget.selection;
    }
    if (oldWidget.selection != widget.selection) _selected = widget.selection;
  }

  int? get selectedId => _selected?.id;
  bool get ready => _pages.ready;
  bool get reading => _pages.reading;
  bool get hasGroups => _pages.page?.groups.isNotEmpty ?? false;
  bool get missing =>
      _pages.ready &&
      !_pages.index.status.active &&
      !_pages.reading &&
      !_pages.failed &&
      (_pages.page?.groups.isEmpty == true ||
          _pages.index.status.total == 0 &&
              _pages.index.status.stage == LibraryIndexStage.finished);
  LibraryPlaceFilter? get selection {
    final area = _selected;
    if (area == null || _pages.reading || _pages.failed) return null;
    return (area: area, cursor: _pages.cursor);
  }

  LibraryIndexLabels get labels {
    final strings = context.l10n;
    return (
      id: "places",
      intro: strings.placeIntro,
      prepare: strings.placePreparing,
      start: strings.placeStart,
      startIcon: Symbols.location_on_rounded,
      stopping: strings.placeStopping,
      progress: strings.qualityProgress,
    );
  }

  String? get error {
    if (_pages.index.status.stage == LibraryIndexStage.failed) {
      return context.l10n.placeFailure;
    }
    return _pages.failed ? context.l10n.placeListFailure : null;
  }

  Widget? get retry => _pages.failed
      ? TextButton.icon(
          onPressed: () => _pages.reload(),
          icon: const Icon(Symbols.refresh_rounded),
          label: Text(context.l10n.retry),
        )
      : null;

  void _select(LibraryPlace place) {
    if (_pages.reading || _pages.failed) return;
    setState(() => _selected = place);
    widget.onSelected?.call((area: place, cursor: _pages.cursor));
  }

  Widget panel({required bool wide, double? height}) => _PlacesPanel(
    page: _pages.page!,
    wide: wide,
    height: height,
    selection: _selected,
    onSelect: _select,
    previous: !_pages.hasPrevious || _pages.reading
        ? null
        : () => _pages.previous(),
    next: switch (_pages.page?.nextOffset) {
      final n? when !_pages.reading => () => _pages.next(n),
      _ => null,
    },
    hasPrevious: _pages.offset > 0,
  );

  @override
  Widget build(BuildContext context) => widget.builder(context, this);
}

class _PlacesPanel extends StatelessWidget {
  const _PlacesPanel({
    required this.wide,
    required this.page,
    required this.selection,
    required this.onSelect,
    required this.previous,
    required this.next,
    required this.hasPrevious,
    this.height,
  });
  final bool wide;
  final LibraryPlacePage page;
  final LibraryPlace? selection;
  final ValueChanged<LibraryPlace> onSelect;
  final VoidCallback? previous;
  final VoidCallback? next;
  final bool hasPrevious;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final colors = AmeWorkbenchSurfaces.of(context);
    final strings = context.l10n;
    final groups = page.groups;
    final map = LibraryPlacesMap(
      groups: groups,
      selection: selection,
      select: onSelect,
      followSelection: height == null,
    );
    final list = Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: AmeScrollMotion(
              key: ValueKey(groups.first.area.id),
              child: ListView.builder(
                primary: true,
                itemCount: groups.length,
                itemBuilder: (context, i) {
                  final row = groups[i];
                  return ListTile(
                    key: ValueKey("place-${row.area.id}"),
                    title: Text(
                      libraryPlaceLabel(strings, row.area),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    leading: height == null
                        ? const Icon(Symbols.location_on_rounded, size: 20)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox.square(
                              dimension: 44,
                              child: LibraryAlbumCover(
                                row.cover,
                                fallback: Symbols.location_on_rounded,
                              ),
                            ),
                          ),
                    subtitle: height == null
                        ? null
                        : Text(strings.photoCount(row.files)),
                    trailing: height != null
                        ? null
                        : Text(
                            strings.fileCount(row.files),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    minLeadingWidth: 20,
                    horizontalTitleGap: 8,
                    selected: selection?.id == row.area.id,
                    selectedTileColor: colors.selection,
                    selectedColor: colors.onSelection,
                    shape: LibraryWorkbenchMetrics.sidebarRowShape,
                    onTap: () => onSelect(row.area),
                  );
                },
              ),
            ),
          ),
          if (hasPrevious || page.nextOffset != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AmeTooltip(
                  message: strings.previousPage,
                  child: IconButton(
                    onPressed: previous,
                    icon: const Icon(Symbols.chevron_left_rounded),
                  ),
                ),
                AmeTooltip(
                  message: strings.nextPage,
                  child: IconButton(
                    onPressed: next,
                    icon: const Icon(Symbols.chevron_right_rounded),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
    // Keep the map and the list mounted across the desktop breakpoint.
    final compactMapHeight =
        (MediaQuery.sizeOf(context).width - 128).clamp(0, 512) / 2;
    return SizedBox(
      height: height ?? (wide ? 271 : compactMapHeight + 212),
      child: Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: wide ? 16 : 12,
        children: [
          Expanded(
            child: height == null
                ? Center(child: AspectRatio(aspectRatio: 2, child: map))
                : map,
          ),
          SizedBox(
            width: wide ? 262 : null,
            height: wide
                ? null
                : height == null
                ? 200
                : height! * .42,
            child: list,
          ),
        ],
      ),
    );
  }
}
