import "package:flutter/foundation.dart";

import "../domain/library_photo_index.dart";

/// Transient resource constraints do not change saved feature choices.
abstract interface class LibraryBackgroundAnalysis {
  void setSuspended(bool suspended);
  void memoryPressure();
}

/// Controls automatic work and its stored results independently of browsing.
abstract interface class LibraryAnalysisControl implements Listenable {
  bool get checked;
  bool get automatic;
  LibraryIndexProgress get status;
  Future<void> inspect();
  Future<void> enable({bool retry = false});
  Future<void> disable({bool clear = false});
}
