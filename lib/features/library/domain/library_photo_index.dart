enum LibraryPhotoIndex { text, quality, places, people }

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
    this.downloaded = 0,
    this.packageSize = 0,
  });

  final LibraryIndexStage stage;
  final int completed;
  final int skipped;
  final int total;
  final int cursor;
  final int downloaded;
  final int packageSize;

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
    downloaded: downloaded,
    packageSize: packageSize,
  );
}

class LibraryPhotoLine {
  const LibraryPhotoLine({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

typedef LibraryPhotoText = ({List<LibraryPhotoLine> lines, bool skipped});
