import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";
import "library_photo_index_controller.dart";
import "library_quality_scope.dart";
import "library_query_update.dart";
import "library_result_change.dart";
import "library_result_refresh_queue.dart";

typedef FollowQualityResults =
    Future<LibraryQueryUpdateOutcome> Function(
      LibraryQualityAdvanced change, {
      required bool Function() stillWanted,
    });

/// Keeps the displayed quality issue pinned while the index grows. Each
/// publication reads a coherent cursor, even if the worker advances meanwhile.
class LibraryQualityPublication extends ChangeNotifier {
  LibraryQualityPublication(this.index, this._follow) {
    index.addListener(_observe);
    unawaited(_inspect());
  }

  final LibraryPhotoIndexController index;
  final FollowQualityResults _follow;
  late final _updates = LibraryResultRefreshQueue<int>(_publish);
  Timer? _recount;
  bool _ready = false;
  bool _disposed = false;
  LibraryGalleryQuery? _scope;
  bool _canFollow = false;
  LibraryIndexProgress? _displayed;
  LibraryIndexProgress? _requested;
  BigInt? _revision;
  int _generation = 0;

  bool get ready => _ready;
  Map<LibraryQualityIssue, int>? get issueCounts => _displayed?.qualityCounts;

  LibraryGalleryQuery choose(
    LibraryGalleryQuery query,
    LibraryQualityIssue issue,
  ) {
    final progress = index.status;
    _requested = progress;
    return LibraryQualityScope.choose(query, issue, progress.cursor);
  }

  void attach({
    required LibraryGalleryQuery scope,
    required bool canFollow,
    required BigInt? revision,
  }) {
    if (_scope != scope || _canFollow != canFollow) {
      _scope = scope;
      _canFollow = canFollow;
      _generation++;
      _updates.clear();
    }
    if (_revision != null &&
        revision != null &&
        _revision != revision &&
        !index.automatic) {
      _recount?.cancel();
      _recount = Timer(const Duration(milliseconds: 350), _inspect);
    }
    _revision = revision;
    _schedule();
  }

  Future<void> _inspect() async {
    await index.inspect();
    if (_disposed) return;
    _ready = true;
    _observe();
  }

  void _observe() {
    if (_disposed) return;
    _schedule();
    notifyListeners();
  }

  // The scan counter stays live. The four category counts travel with the
  // photo wall, including while a selection or a preview holds it still.
  void _bindCounts(int? cursor, LibraryIndexProgress progress) {
    if (progress.cursor == 0) {
      _displayed = _requested = null;
    } else if (cursor == progress.cursor) {
      _displayed = progress;
    } else if (cursor != _displayed?.cursor) {
      _displayed = cursor == _requested?.cursor ? _requested : null;
    }
  }

  void _schedule() {
    final progress = index.status;
    final filter = _scope?.metadataFilter.quality;
    _bindCounts(filter?.cursor, progress);
    if (!_ready ||
        !_canFollow ||
        filter == null ||
        !LibraryQualityAdvanced.canPublish(filter, progress)) {
      _updates.clear();
      return;
    }
    _updates.request(
      progress.cursor,
      delay: progress.active && filter.cursor != 0
          ? const Duration(seconds: 2)
          : Duration.zero,
    );
  }

  Future<LibraryQueryUpdateOutcome> _publish(int cursor) async {
    final scope = _scope;
    final progress = index.status;
    if (scope == null || cursor != progress.cursor) {
      return LibraryQueryUpdateOutcome.superseded;
    }
    final generation = _generation;
    final erased = index.erased;
    _requested = progress;
    return _follow(
      LibraryQualityAdvanced(scope, progress),
      stillWanted: () =>
          !_disposed && generation == _generation && erased == index.erased,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    index.removeListener(_observe);
    _updates.dispose();
    _recount?.cancel();
    super.dispose();
  }
}
