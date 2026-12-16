import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../application/library_places.dart";
import "../../domain/library_metadata_filter.dart";
import "../../domain/library_photo_index.dart";
import "../../domain/library_place.dart";
import "../library_place_strings.dart";
import "library_photo_index_controls.dart";
import "library_places_map.dart";
import "library_workbench_metrics.dart";

Future<LibraryMetadataFilter?> showLibraryPlaces(
  BuildContext context,
  LibraryPlaces places, {
  LibraryMetadataFilter? filter,
}) => showDialog<LibraryMetadataFilter>(
  context: context,
  builder: (_) => _PlacesDialog(places, filter),
);

class _PlacesDialog extends StatefulWidget {
  const _PlacesDialog(this.places, this.filter);
  final LibraryPlaces places;
  final LibraryMetadataFilter? filter;

  @override
  State<_PlacesDialog> createState() => _PlacesDialogState();
}

class _PlacesDialogState extends State<_PlacesDialog> {
  late final _index = widget.places.index;
  late LibraryPlace? _selected = widget.filter?.place?.area;
  late int _erased;
  bool _ready = false;
  bool _reading = false;
  bool _failed = false;
  int _cursor = 0;
  final _previousOffsets = <int>[];
  int _offset = 0;
  int _epoch = 0;
  LibraryPlacePage? _page;

  @override
  void initState() {
    super.initState();
    _erased = _index.erased;
    _index.addListener(_changed);
    unawaited(
      _index.inspect().then((_) {
        if (!mounted) return;
        _ready = true;
        _changed();
      }),
    );
  }

  @override
  void dispose() {
    _index.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!_ready) return;
    final status = _index.status;
    if (_erased != _index.erased) {
      _epoch++;
      _erased = _index.erased;
      _cursor = 0;
      _previousOffsets.clear();
      _offset = 0;
      _reading = false;
      _failed = false;
      _selected = null;
      _page = null;
    }
    // Keep a stable page as the index advances. Publish fresh counts on completion.
    if (status.cursor > 0 &&
        !_failed &&
        !_reading &&
        (_cursor == 0 ||
            (!status.active && _offset == 0 && status.cursor != _cursor))) {
      unawaited(_read(status.cursor, 0));
    } else {
      setState(() {});
    }
  }

  Future<void> _read(int cursor, int offset) async {
    final request = ++_epoch;
    setState(() {
      _reading = true;
      _failed = false;
    });
    try {
      final page = await widget.places.page(cursor: cursor, offset: offset);
      if (!mounted || request != _epoch) return;
      _cursor = cursor;
      if (offset == 0) {
        _previousOffsets.clear();
      } else if (offset > _offset) {
        _previousOffsets.add(_offset);
      } else if (offset < _offset) {
        _previousOffsets.removeLast();
      }
      _offset = offset;
      _page = page;
      if (page.groups.every((group) => group.area.id != _selected?.id)) {
        _selected = null;
      }
    } on Object {
      if (!mounted || request != _epoch) return;
      _failed = true;
    }
    _reading = false;
    _changed();
  }

  void _select(LibraryPlace place) => setState(() => _selected = place);

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final status = _index.status;
    final filter = widget.filter;
    final selected = _selected;
    final page = _page;
    final show = _ready && page != null && page.groups.isNotEmpty;
    final wide =
        MediaQuery.sizeOf(context).width >= 960 &&
        MediaQuery.textScalerOf(context).scale(14) <= 19;
    return LibraryPhotoIndexControls(
      title: strings.placeTitle,
      contentWidth: !show
          ? 440
          : wide
          ? 820
          : 512,
      index: _index,
      ready: _ready,
      labels: (
        id: "places",
        intro: strings.placeIntro,
        prepare: strings.placePreparing,
        start: strings.placeStart,
        resume: strings.resume,
        stopping: strings.placeStopping,
        clear: strings.placeClear,
        confirm: strings.placeConfirm,
        impact: strings.placeClearBody,
        progress: strings.qualityProgress,
      ),
      onCleared: () {
        if (filter != null && filter.place != null) {
          Navigator.pop(context, filter.copyWith(clearPlace: true));
        }
      },
      error: status.stage == LibraryIndexStage.failed
          ? strings.placeFailure
          : _failed
          ? strings.placeListFailure
          : null,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.close),
        ),
        if (filter != null && show)
          FilledButton(
            key: const Key("place-apply"),
            onPressed: selected == null || _reading || _failed
                ? null
                : () => Navigator.pop(
                    context,
                    filter.copyWith(place: (area: selected, cursor: _cursor)),
                  ),
            child: Text(strings.apply),
          ),
      ],
      children: [
        if (_failed)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _read(status.cursor, 0),
              icon: const Icon(Symbols.refresh_rounded),
              label: Text(strings.retry),
            ),
          ),
        if (show) ...[
          Text(
            strings.placeOverview,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          _PlacesPanel(
            wide: wide,
            page: page,
            selection: selected,
            onSelect: _select,
            previous: _previousOffsets.isEmpty || _reading
                ? null
                : () => _read(_cursor, _previousOffsets.last),
            next: switch (page.nextOffset) {
              final n? when !_reading => () => _read(_cursor, n),
              _ => null,
            },
            hasPrevious: _offset > 0,
          ),
          if (filter != null)
            Text(
              strings.placeChoose,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
        if (_reading) const AmeLinearProgress(),
        if (_ready &&
            !status.active &&
            !_reading &&
            !_failed &&
            (_page?.groups.isEmpty == true ||
                status.total == 0 &&
                    status.stage == LibraryIndexStage.finished))
          Text(strings.placeMissing),
      ],
    );
  }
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
  });
  final bool wide;
  final LibraryPlacePage page;
  final LibraryPlace? selection;
  final ValueChanged<LibraryPlace> onSelect;
  final VoidCallback? previous;
  final VoidCallback? next;
  final bool hasPrevious;

  @override
  Widget build(BuildContext context) {
    final colors = AmeWorkbenchSurfaces.of(context);
    final strings = context.l10n;
    final groups = page.groups;
    final map = LibraryPlacesMap(
      groups: groups,
      selection: selection,
      select: onSelect,
    );
    final list = Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: AmeScrollMotion(
              child: ListView.builder(
                key: ValueKey(groups.first.area.id),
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
                    leading: const Icon(Symbols.location_on_rounded, size: 20),
                    trailing: Text(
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
      height: wide ? 271 : compactMapHeight + 212,
      child: Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: wide ? 16 : 12,
        children: [
          Expanded(
            child: Center(child: AspectRatio(aspectRatio: 2, child: map)),
          ),
          SizedBox(
            width: wide ? 262 : null,
            height: wide ? null : 200,
            child: list,
          ),
        ],
      ),
    );
  }
}
