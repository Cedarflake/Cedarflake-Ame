import "dart:convert";

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../coordination/library_place_camera.dart";

/// Natural Earth polygon rings and polylines use integer millidegrees.
class LibraryPlaceGeography {
  const LibraryPlaceGeography(this.land, this.rivers, this.lakes);

  final Path land;
  final Path rivers;
  final Path lakes;

  static Future<LibraryPlaceGeography> load() => rootBundle.loadStructuredData(
    "assets/map/land.json",
    (coast) async {
      final water =
          jsonDecode(await rootBundle.loadString("assets/map/water.json"))
              as List<Object?>;
      final polygons = jsonDecode(coast) as List<Object?>;
      final rings = polygons.cast<List<Object?>>().expand((polygon) => polygon);
      return LibraryPlaceGeography(
        _shape(rings, closed: true),
        _shape(water.first as List<Object?>, closed: false),
        _shape(water.last as List<Object?>, closed: true),
      );
    },
  );

  static Path _shape(Iterable<Object?> parts, {required bool closed}) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final part in parts.cast<List<Object?>>()) {
      final points = part.cast<int>();
      for (var i = 0; i < points.length; i += 2) {
        final x = (points[i] + 180000) / 360000;
        final y = (90000 - points[i + 1]) / 180000;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (closed) path.close();
    }
    return path;
  }
}

class LibraryPlaceMapPainter extends CustomPainter {
  const LibraryPlaceMapPainter(this.geography, this.colors);
  final LibraryPlaceGeography geography;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final world = LibraryPlaceCamera.world(size);
    canvas.translate(world.left, world.top);
    canvas.scale(world.width, world.height);
    final ground = colors.surfaceContainerLowest;
    canvas.drawPath(geography.land, Paint()..color = ground);
    canvas.drawPath(
      geography.lakes,
      Paint()..color = colors.surfaceContainerHighest,
    );
    canvas.drawPath(
      geography.rivers,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = colors.primary.withValues(alpha: .28),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(LibraryPlaceMapPainter old) =>
      geography != old.geography || colors != old.colors;
}
