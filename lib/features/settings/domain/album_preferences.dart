class AlbumPreferences {
  const AlbumPreferences({this.askBeforeAdding = true, this.defaultAlbumId});

  final bool askBeforeAdding;
  final String? defaultAlbumId;

  factory AlbumPreferences.fromStoredValue(Object? value) {
    if (value is! Map<String, Object?>) return const AlbumPreferences();
    final id = value["defaultAlbumId"];
    return AlbumPreferences(
      askBeforeAdding: value["askBeforeAdding"] != false,
      defaultAlbumId: id is String && id.isNotEmpty ? id : null,
    );
  }

  Map<String, Object?> toStoredValue() => {
    "askBeforeAdding": askBeforeAdding,
    "defaultAlbumId": defaultAlbumId,
  };
}

class MemoryPreferences {
  const MemoryPreferences({
    this.skipScreenshots = true,
    this.excludedRoots = const [],
    this.hiddenAssets = const [],
  });

  final bool skipScreenshots;
  final List<String> excludedRoots;
  final List<String> hiddenAssets;

  factory MemoryPreferences.fromStoredValue(Object? value) {
    if (value is! Map<String, Object?>) return const MemoryPreferences();
    List<String> ids(String key, int limit) {
      final saved = value[key];
      if (saved is! List) return const [];
      return List.unmodifiable(
        saved
            .whereType<String>()
            .where((item) => item.isNotEmpty && item.length <= 256)
            .take(limit)
            .toSet(),
      );
    }

    return MemoryPreferences(
      skipScreenshots: value["skipScreenshots"] != false,
      excludedRoots: ids("excludedRoots", 1024),
      hiddenAssets: ids("hiddenAssets", 16384),
    );
  }

  Map<String, Object?> toStoredValue() => {
    "skipScreenshots": skipScreenshots,
    "excludedRoots": excludedRoots,
    "hiddenAssets": hiddenAssets,
  };

  MemoryPreferences hide(String id) {
    if (hiddenAssets.contains(id)) return this;
    if (hiddenAssets.length >= 16384) {
      throw StateError("Hidden photo limit reached");
    }
    return MemoryPreferences(
      skipScreenshots: skipScreenshots,
      excludedRoots: excludedRoots,
      hiddenAssets: List.unmodifiable([...hiddenAssets, id]),
    );
  }
}
