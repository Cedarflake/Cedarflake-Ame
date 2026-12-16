import "library_metadata_filter.dart";

enum LibraryPhotoIndex { text, quality, places, people }

typedef LibraryIndexConfiguration = ({bool enabled, bool bundled});

enum LibraryIndexStage {
  off,
  preparing,
  downloading,
  reading,
  waiting,
  stopping,
  finished,
  failed,
}

class LibraryIndexProgress {
  const LibraryIndexProgress(
    this.stage, {
    this.completed = 0,
    this.skipped = 0,
    this.total = 0,
    this.cursor = 0,
    this.hasRecords = false,
    this.downloaded = 0,
    this.packageSize = 0,
    this.qualityCounts = const {},
  });

  final LibraryIndexStage stage;
  final int completed;
  final int skipped;
  final int total;
  final int cursor;
  final bool hasRecords;
  final int downloaded;
  final int packageSize;
  final Map<LibraryQualityIssue, int> qualityCounts;

  bool get active => switch (stage) {
    LibraryIndexStage.preparing ||
    LibraryIndexStage.downloading ||
    LibraryIndexStage.reading ||
    LibraryIndexStage.waiting => true,
    _ => false,
  };

  LibraryIndexProgress at(LibraryIndexStage next) => LibraryIndexProgress(
    next,
    completed: completed,
    skipped: skipped,
    total: total,
    cursor: cursor,
    hasRecords: hasRecords,
    downloaded: downloaded,
    packageSize: packageSize,
    qualityCounts: qualityCounts,
  );
}

class LibraryPhotoLine {
  const LibraryPhotoLine({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    this.cuts = const [],
    this.vertical = false,
  });
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
  final List<int> cuts;
  final bool vertical;
}

typedef LibraryPhotoText = ({List<LibraryPhotoLine> lines, bool skipped});
