import "dart:convert";

import "package:flutter/services.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../domain/library_place.dart";
import "../library_place_strings.dart";

class LibraryPlacesMap extends StatefulWidget {
  const LibraryPlacesMap({
    required this.groups,
    required this.selection,
    required this.select,
    super.key,
  });

  final List<LibraryPlaceGroup> groups;
  final LibraryPlace? selection;
  final ValueChanged<LibraryPlace> select;

  @override
  State<LibraryPlacesMap> createState() => _LibraryPlacesMapState();
}

class _LibraryPlacesMapState extends State<LibraryPlacesMap> {
  final _view = TransformationController();
  late Future<Path> _coast = _coastline();

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  Offset _project(LibraryCoordinates point, Size size) => Offset(
    (point.longitudeE5 + 18000000) / 36000000 * size.width,
    (9000000 - point.latitudeE5) / 18000000 * size.height,
  );

  void _zoom(Size size, double ratio) {
    final scale = (_view.value.getMaxScaleOnAxis() * ratio).clamp(1.0, 24.0);
    final center = size.center(Offset.zero);
    final point = _view.toScene(center);
    final dx = (center.dx - point.dx * scale).clamp(
      size.width * (1 - scale),
      0.0,
    );
    final dy = (center.dy - point.dy * scale).clamp(
      size.height * (1 - scale),
      0.0,
    );
    _view.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  Widget _markers(Size size) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    final bounds = (Offset.zero & size).inflate(12);
    final selection = widget.selection;
    final pins = <Widget>[];
    Widget? selectedPin;
    for (final group in widget.groups.reversed) {
      final point = MatrixUtils.transformPoint(
        _view.value,
        _project(group.area.center, size),
      );
      if (!bounds.contains(point)) {
        continue;
      }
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

            onPressed: () => widget.select(group.area),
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
      if (selected) {
        selectedPin = marker;
      } else {
        pins.add(marker);
      }
    }
    return Stack(children: [...pins, ?selectedPin]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.l10n;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: FutureBuilder<Path>(
          future: _coast,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _coast = _coastline()),
                  icon: const Icon(Symbols.refresh_rounded),
                  label: Text(strings.retry),
                ),
              );
            }
            final land = snapshot.data;
            if (land == null) return const Center(child: AmeCircularProgress());
            return LayoutBuilder(
              builder: (context, space) {
                final size = space.biggest;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    InteractiveViewer(
                      key: const Key("places-map"),
                      transformationController: _view,
                      maxScale: 24,
                      child: CustomPaint(
                        painter: _Land(land, colors.surfaceContainerLowest),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _view,
                      builder: (_, _) => _markers(size),
                    ),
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
                                onPressed: () =>
                                    _view.value = Matrix4.identity(),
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
              },
            );
          },
        ),
      ),
    );
  }
}

// The bundled coastline uses millidegrees in an equirectangular projection.
Future<Path> _coastline() async {
  final source = await rootBundle.loadString("assets/map/land.json");
  final polygons = jsonDecode(source) as List<Object?>;
  final land = Path()..fillType = PathFillType.evenOdd;
  for (final polygon in polygons.cast<List<Object?>>()) {
    for (final ring in polygon.cast<List<Object?>>()) {
      final points = ring.cast<int>();
      for (var i = 0; i < points.length; i += 2) {
        final x = (points[i] + 180000) / 360000;
        final y = (90000 - points[i + 1]) / 180000;
        if (i == 0) {
          land.moveTo(x, y);
        } else {
          land.lineTo(x, y);
        }
      }
      land.close();
    }
  }
  return land;
}

class _Land extends CustomPainter {
  const _Land(this.land, this.fill);
  final Path land;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    canvas.drawPath(land, Paint()..color = fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Land old) => land != old.land || fill != old.fill;
}
