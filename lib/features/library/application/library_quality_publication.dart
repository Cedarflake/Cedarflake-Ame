import "dart:async";

import "package:flutter/foundation.dart";

import "../domain/library_models.dart";
import "../domain/library_photo_index.dart";
import "library_photo_index_controller.dart";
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
  BigInt? _revision;
  int _generation = 0;

  bool get ready => _ready;

  void attach({
    required LibraryGalleryQuery? scope,
    required BigInt? revision,
  }) {
    if (_scope != scope) {
      _scope = scope;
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

  void _schedule() {
    final progress = index.status;
    final filter = _scope?.metadataFilter.quality;
    if (!_ready ||
        filter == null ||
        filter.cursor == progress.cursor ||
        progress.stage == LibraryIndexStage.failed) {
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
