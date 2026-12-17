import "dart:math";

import "../../application/ports/library_catalog.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../../domain/library_time_snapshot.dart";

typedef LibraryPlaybackOptions = ({int seconds, bool shuffle});

/// A coprime step visits each ordinal exactly once without loading the whole collection.
class LibrarySlideshow {
  LibrarySlideshow({
    required this.count,
    required int start,
    required bool shuffle,
    Random? random,
  }) : _current = start,
       _remaining = count - 1,
       _step = shuffle ? _randomStep(count, random ?? Random()) : 1;

  final int count;
  final int _step;
  int _current;
  int _remaining;

  static int _randomStep(int count, Random random) {
    if (count <= 2) return 1;
    var step = 2 + random.nextInt(count - 2);
    while (step.gcd(count) != 1) {
      step++;
    }
    return step;
  }

  int? next() {
    if (_remaining <= 0) return null;
    _remaining--;
    _current = (_current + _step) % count;
    return _current;
  }
}

Future<LibraryAsset?> loadSlideshowPhoto(
  LibraryCatalog catalog,
  LibraryState state,
  int index,
) async {
  final local = index - state.windowStartItemOffset;
  if (local >= 0 && local < state.assets.length) return state.assets[local];
  final timeline = state.timeline;
  if (timeline == null) return null;
  final manifest = state.layoutManifest;
  if (timeline.buckets.isEmpty &&
      manifest != null &&
      manifest.queryId == state.queryId &&
      manifest.revision == state.catalogRevision &&
      index >= 0 &&
      index < manifest.itemCount &&
      catalog is LibraryQueryAnchorCatalog) {
    final location = manifest.locationIdAt(index);
    final page = await (catalog as LibraryQueryAnchorCatalog)
        .loadAroundLocation(
          maxItems: 1,
          query: state.query,
          anchorLocationId: location,
        );
    if (page.queryId != state.queryId ||
        page.revision != state.catalogRevision ||
        page.queryAnchorResolution?.ordinal != index) {
      return null;
    }
    for (final asset in page.assets) {
      if (asset.locationId == location) return asset;
    }
    return null;
  }
  var offset = index;
  for (final bucket in timeline.buckets) {
    if (offset >= bucket.itemCount) {
      offset -= bucket.itemCount;
      continue;
    }
    final result = await catalog.resolveTimeIntent(
      maxItems: 1,
      query: state.query,
      intent: LibraryTimeIntent(monthKey: bucket.monthKey, itemOffset: offset),
    );
    if (result.snapshot.queryId != state.queryId ||
        result.snapshot.revision != state.catalogRevision ||
        result.targetItemOffset != index) {
      return null;
    }
    final slot = index - result.windowStartItemOffset;
    if (slot < 0 || slot >= result.snapshot.assets.length) return null;
    return result.snapshot.assets[slot];
  }
  return null;
}
