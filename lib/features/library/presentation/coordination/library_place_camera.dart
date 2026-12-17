import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../domain/library_place.dart";

/// All coordinates use the same equirectangular projection as the offline land.
abstract final class LibraryPlaceCamera {
  static const maxScale = 96.0;

  // Preserve the equirectangular aspect ratio in a resizable desktop pane.
  static Rect world(Size size) {
    final width = math.min(size.width, size.height * 2);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: width,
      height: width / 2,
    );
  }

  static Offset project(LibraryCoordinates point, Size size) {
    final bounds = world(size);
    return bounds.topLeft +
        Offset(
          (point.longitudeE5 + 18000000) / 36000000 * bounds.width,
          (9000000 - point.latitudeE5) / 18000000 * bounds.height,
        );
  }

  static Offset resizeFocus(Offset point, Size from, Size to) {
    final before = world(from);
    final after = world(to);
    return after.center +
        (point - before.center) * (after.width / before.width);
  }

  static Matrix4 at(Size size, Offset focus, double scale, {double lift = 0}) {
    final z = scale.clamp(1.0, maxScale);
    final center = size.center(Offset.zero);
    final dx = (center.dx - focus.dx * z).clamp(size.width * (1 - z), 0.0);
    final dy = (center.dy - lift - focus.dy * z).clamp(
      size.height * (1 - z),
      0.0,
    );
    return Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(z, z, z, 1);
  }

  static Matrix4 fit(Size size, List<LibraryPlaceGroup> groups) {
    if (size.isEmpty || groups.isEmpty) return Matrix4.identity();
    final origin = project(groups.first.area.center, size);
    var bounds = Rect.fromPoints(origin, origin);
    for (final group in groups.skip(1)) {
      final point = project(group.area.center, size);
      bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
    }
    // Allow for the anchor above each coordinate and the controls at bottom right.
    final scale = bounds.size == Size.zero
        ? 8.0
        : math.min(
            bounds.width == 0 ? maxScale : (size.width - 76) / bounds.width,
            bounds.height == 0 ? maxScale : (size.height - 104) / bounds.height,
          );
    return at(size, bounds.center, scale, lift: 8);
  }
}
