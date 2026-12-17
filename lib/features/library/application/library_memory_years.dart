import "dart:math" as math;

import "../domain/library_models.dart";
import "../domain/library_state.dart";
import "library_foreground_reads.dart";
import "ports/library_catalog.dart";

typedef LibraryMemoryYear = ({int year, String month, int start, int count});

/// On this day contains a single month and day per year, in capture-date order.
List<LibraryMemoryYear> memoryYears(LibraryTimeline timeline) {
  final years = <LibraryMemoryYear>[];
  var start = 0;
  for (final bucket in timeline.buckets) {
    final month = bucket.monthKey;
    if (month != null && bucket.itemCount > 0) {
      years.add((
        year: int.parse(month.substring(0, 4)),
        month: month,
        start: start,
        count: bucket.itemCount,
      ));
    }
    start += bucket.itemCount;
  }
  return years;
}

class LibraryMemoryCoverRequest {
  LibraryMemoryCoverRequest(
    this.year,
    LibraryState state,
    LibraryTimeline timeline,
  ) : query = state.query,
      revision = timeline.revision,
      queryId = timeline.queryId,
      retained = _retained(year, state);

  final LibraryMemoryYear year;
  final LibraryGalleryQuery query;
  final BigInt revision;
  final String queryId;
  final List<LibraryAsset>? retained;

  static List<LibraryAsset>? _retained(
    LibraryMemoryYear year,
    LibraryState state,
  ) {
    final start = year.start - state.windowStartItemOffset;
    final end = start + math.min<int>(year.count, 3);
    if (start < 0 ||
        end > state.assets.length ||
        state.timeline?.queryId != state.queryId ||
        state.timeline?.revision != state.catalogRevision) {
      return null;
    }
    return state.assets.sublist(start, end);
  }

  Future<List<LibraryAsset>> load(LibraryCatalog catalog) async {
    final count = math.min(3, year.count);
    final page = await libraryForegroundReads.run(
      () => catalog.loadAtTime(
        maxItems: count,
        query: query,
        anchor: LibraryTimeAnchor(
          revision: revision,
          queryId: queryId,
          monthKey: year.month,
          itemOffset: 0,
        ),
      ),
    );
    if (page.revision != revision ||
        page.queryId != queryId ||
        page.assets.length != count) {
      throw const LibraryCatalogFailure(
        code: "catalog_cursor_stale",
        message: "The memory year changed while reading its cover",
      );
    }
    return page.assets;
  }
}
