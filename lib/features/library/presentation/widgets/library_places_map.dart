import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../domain/library_place.dart";
import "../coordination/library_place_camera.dart";
import "../library_place_strings.dart";
import "library_place_geography.dart";

class LibraryPlacesMap extends StatefulWidget {
  const LibraryPlacesMap({
    required this.groups,
    required this.selection,
    required this.select,
    this.followSelection = true,
    super.key,
  });

  final List<LibraryPlaceGroup> groups;
  final LibraryPlace? selection;
  final ValueChanged<LibraryPlace> select;
  final bool followSelection;

  @override
  State<LibraryPlacesMap> createState() => _LibraryPlacesMapState();
}

class _LibraryPlacesMapState extends State<LibraryPlacesMap> {
  late Future<LibraryPlaceGeography> _geography = LibraryPlaceGeography.load();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: FutureBuilder<LibraryPlaceGeography>(
          future: _geography,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _geography = LibraryPlaceGeography.load()),
                  icon: const Icon(Symbols.refresh_rounded),
                  label: Text(strings.retry),
                ),
              );
            }
            final geography = snapshot.data;
            if (geography == null) {
              return Center(
                child: AmeLoadingProgress(
                  semanticsLabel: strings.placePreparing,
                ),
              );
            }
            return LayoutBuilder(
              builder: (context, space) => _MapViewport(
                geography: geography,
                map: widget,
                size: space.biggest,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MapViewport extends StatefulWidget {
  const _MapViewport({
    required this.geography,
    required this.map,
    required this.size,
  });
  final LibraryPlaceGeography geography;
  final LibraryPlacesMap map;
  final Size size;

  @override
  State<_MapViewport> createState() => _MapViewportState();
}

class _MapViewportState extends State<_MapViewport> {
  late final _view = TransformationController(
    LibraryPlaceCamera.fit(widget.size, widget.map.groups),
  );
  bool _manual = false;

  @override
  void didUpdateWidget(_MapViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    final size = widget.size;
    final previous = oldWidget.map.groups;
    final groups = widget.map.groups;
    final moved =
        !identical(previous, groups) &&
        (previous.length != groups.length ||
            previous.indexed.any(
              (pair) => pair.$2.area.id != groups[pair.$1].area.id,
            ));
    if (moved || (oldWidget.size != size && !_manual)) {
      _manual = false;
      _view.value = LibraryPlaceCamera.fit(size, groups);
    } else if (oldWidget.size != size &&
        !oldWidget.size.isEmpty &&
        !size.isEmpty) {
      final point = _view.toScene(oldWidget.size.center(Offset.zero));
      _view.value = LibraryPlaceCamera.at(
        size,
        LibraryPlaceCamera.resizeFocus(point, oldWidget.size, size),
        _view.value.getMaxScaleOnAxis(),
      );
    }
    final selection = widget.map.selection;
    if (widget.map.followSelection &&
        selection != null &&
        selection.id != oldWidget.map.selection?.id) {
      final point = LibraryPlaceCamera.project(selection.center, size);
      final position = MatrixUtils.transformPoint(_view.value, point);
      if (!(Offset.zero & size).deflate(22).contains(position)) {
        _view.value = LibraryPlaceCamera.at(
          size,
          point,
          _view.value.getMaxScaleOnAxis(),
        );
      }
    }
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _reset() {
    _manual = true;
    _view.value = Matrix4.identity();
  }

  void _zoom(Size size, double ratio) {
    _manual = true;
    _view.value = LibraryPlaceCamera.at(
      size,
      _view.toScene(size.center(Offset.zero)),
      _view.value.getMaxScaleOnAxis() * ratio,
    );
  }

  Widget _markers(Size size) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    final bounds = Offset.zero & size;
    final selection = widget.map.selection;
    final positions = <int, Offset>{};
    for (final group in widget.map.groups) {
      final point = MatrixUtils.transformPoint(
        _view.value,
        LibraryPlaceCamera.project(group.area.center, size),
      );
      if (bounds.inflate(12).contains(point)) positions[group.area.id] = point;
    }
    final occupied = [
      Rect.fromLTWH(size.width - 136, size.height - 56, 136, 56),
      for (final point in positions.values)
        Rect.fromLTWH(point.dx - 14, point.dy - 26, 28, 30),
    ];
    final pins = <Widget>[];
    final names = <Widget>[];
    final groups = widget.map.groups;
    for (final group in [
      ...groups.where((g) => g.area.id == selection?.id),
      ...groups.where((g) => g.area.id != selection?.id),
    ]) {
      final point = positions[group.area.id];
      if (point == null) continue;
      final selected = group.area.id == selection?.id;
      final label = libraryPlaceLabel(strings, group.area);
      final marker = Positioned(
        key: ValueKey("pin-${group.area.id}"),
        left: point.dx - 20,
        top: point.dy - 30,
        child: AmeTooltip(
          message: strings.labelAndValue(label, strings.fileCount(group.files)),
          child: IconButton(
            isSelected: selected,

            onPressed: () => widget.map.select(group.area),
            style: IconButton.styleFrom(
              fixedSize: const Size.square(40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              Symbols.location_on_rounded,
              fill: 1,
              color: selected ? colors.tertiary : colors.primary,
              shadows: [Shadow(color: colors.surface, blurRadius: 3)],
            ),
          ),
        ),
      );
      pins.add(marker);
      if ((_view.value.getMaxScaleOnAxis() > 1.15 || selected) &&
          group.area.english.isNotEmpty) {
        final name = _name(
          point,
          libraryPlaceName(strings, group.area),
          selected,
          occupied,
          bounds,
        );
        if (name != null) names.add(name);
      }
    }
    return Stack(children: [...names, ...pins.reversed]);
  }

  Widget? _name(
    Offset point,
    String label,
    bool selected,
    List<Rect> occupied,
    Rect bounds,
  ) {
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final width = (label.length * 12 * scale + 6).clamp(30.0, 132.0);
    final height = 18 * scale + 4;
    for (final origin in [
      point.translate(-width / 2, 5),
      point.translate(-width / 2, -27 - height),
      point.translate(15, -11 - height / 2),
      point.translate(-15 - width, -11 - height / 2),
      point.translate(-15 - width, -26 - height),
      point.translate(15, -26 - height),
      point.translate(15, 5),
      point.translate(-15 - width, 5),
    ]) {
      final rect = origin & Size(width, height);
      if (!bounds.contains(rect.topLeft) ||
          !bounds.contains(rect.bottomRight) ||
          occupied.any(rect.overlaps)) {
        continue;
      }
      occupied.add(rect.inflate(2));
      return Positioned.fromRect(
        rect: rect,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected
                      ? theme.colorScheme.tertiary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    final size = widget.size;
    return Stack(
      fit: StackFit.expand,
      children: [
        InteractiveViewer(
          key: const Key("places-map"),
          transformationController: _view,
          maxScale: LibraryPlaceCamera.maxScale,
          onInteractionUpdate: (_) => _manual = true,
          child: CustomPaint(
            painter: LibraryPlaceMapPainter(widget.geography, colors),
          ),
        ),
        ListenableBuilder(listenable: _view, builder: (_, _) => _markers(size)),
        Positioned(
          bottom: 8,
          right: 8,
          child: Material(
            color: colors.surface,
            shape: const StadiumBorder(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AmeTooltip(
                  message: strings.zoomOut,
                  child: IconButton(
                    icon: const Icon(Symbols.remove_rounded),
                    onPressed: () => _zoom(size, 0.5),
                  ),
                ),
                AmeTooltip(
                  message: strings.placeReset,
                  child: IconButton(
                    icon: const Icon(Symbols.public_rounded),
                    onPressed: _reset,
                  ),
                ),
                AmeTooltip(
                  message: strings.zoomIn,
                  child: IconButton(
                    icon: const Icon(Symbols.add_rounded),
                    onPressed: () => _zoom(size, 2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
