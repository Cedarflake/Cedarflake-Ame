import "../../domain/library_models.dart";

/// Keeps left/right order across refreshed member pages without selecting
/// another photo that later occupies the same file location.
class LibraryDuplicateComparison {
  final Map<String, LibraryAsset> _selected = {};

  List<LibraryAsset> get assets => List.unmodifiable(_selected.values);
  bool get isEmpty => _selected.isEmpty;
  bool get hasPair => _selected.length == 2;
  bool contains(LibraryAsset asset) => _selected.containsKey(asset.locationId);
  bool canToggle(LibraryAsset asset) => contains(asset) || _selected.length < 2;

  void toggle(LibraryAsset asset) {
    if (contains(asset)) {
      _selected.remove(asset.locationId);
    } else if (_selected.length < 2) {
      _selected[asset.locationId] = asset;
    }
  }

  void clear() => _selected.clear();

  void reconcile(Iterable<LibraryAsset> loaded, {required int total}) {
    final matches = {
      for (final asset in loaded)
        if (contains(asset)) asset.locationId: asset,
    };
    // A page eviction alone says nothing about membership outside the window.
    final complete = loaded.length == total;
    _selected.removeWhere((id, previous) {
      final latest = matches[id];
      if (latest == null) return complete;
      return latest.assetId != previous.assetId ||
          latest.sourceGeneration != previous.sourceGeneration;
    });
    _selected.updateAll((id, previous) => matches[id] ?? previous);
  }
}
