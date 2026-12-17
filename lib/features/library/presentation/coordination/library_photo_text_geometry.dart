import "package:material_ui/material_ui.dart";

import "../../domain/library_photo_index.dart";

/// Maps a detected line to complete grapheme clusters and UTF-16 substring offsets.
class LibraryTextGeometry {
  LibraryTextGeometry._(this.offsets, this.stops);

  static final _fullWidth = RegExp(
    r'^[\p{Unified_Ideograph}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]+$',
    unicode: true,
  );

  final List<int> offsets;
  final List<double> stops;

  factory LibraryTextGeometry(LibraryPhotoLine line) {
    final offsets = [0];
    final ends = <int>[];
    var scalars = 0;
    for (final character in line.text.characters) {
      offsets.add(offsets.last + character.length);
      scalars += character.runes.length;
      ends.add(scalars);
    }
    if (ends.isEmpty) return LibraryTextGeometry._(const [0, 0], const [0, 1]);
    final cuts = line.cuts;
    if (scalars > 0 && cuts.length == scalars - 1) {
      final stops = <double>[
        0,
        for (final end in ends.take(ends.length - 1)) cuts[end - 1] / 65535,
        1,
      ];
      // CTC emission times can place a cut inside a stroke. Snap regular full-width
      // runs to the cell grid only when every boundary is within a quarter cell.
      if (_fullWidth.hasMatch(line.text) &&
          stops.asMap().entries.every(
            (e) => (e.value * ends.length - e.key).abs() <= .25,
          )) {
        return LibraryTextGeometry._(
          offsets,
          List.generate(offsets.length, (i) => i / ends.length),
        );
      }
      return LibraryTextGeometry._(offsets, stops);
    }
    return LibraryTextGeometry._(offsets, _measure(line.text, offsets));
  }

  // Previously indexed lines only have a rectangle. Measure the dragged line lazily.
  static List<double> _measure(String text, List<int> offsets) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontSize: 20)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    );
    try {
      painter.layout();
      final stops = <double>[0];
      for (final offset in offsets.skip(1).take(offsets.length - 2)) {
        final x =
            painter
                .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
                .dx /
            painter.width;
        if (!x.isFinite || x <= stops.last || x >= 1) {
          return List.generate(offsets.length, (i) => i / (offsets.length - 1));
        }
        stops.add(x);
      }
      return stops..add(1);
    } finally {
      painter.dispose();
    }
  }

  int _at(double fraction) {
    var low = 0;
    var high = stops.length - 1;
    while (high - low > 1) {
      final middle = (low + high) ~/ 2;
      if (fraction < stops[middle]) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return low;
  }

  LibraryTextSpan range(int row, double anchor, double extent) {
    final (from, to) = anchor <= extent ? (anchor, extent) : (extent, anchor);
    final start = _at(from);
    final end = _at(to) + 1;
    return (
      row: row,
      start: offsets[start],
      end: offsets[end],
      from: stops[start],
      to: stops[end],
    );
  }
}

typedef LibraryTextSpan = ({
  int row,
  int start,
  int end,
  double from,
  double to,
});
