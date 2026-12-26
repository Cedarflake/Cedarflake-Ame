import "dart:ui" show Color;

import "package:flutter_riverpod/flutter_riverpod.dart";

/// Theme input supplied by the host. No widget needs a native channel.
abstract interface class AmeSystemAccent {
  Future<Color?> read();
  Stream<Color?> get changes;
}

final ameSystemAccentProvider = Provider<AmeSystemAccent>((ref) {
  throw StateError("AmeSystemAccent must be bound during application startup");
});
