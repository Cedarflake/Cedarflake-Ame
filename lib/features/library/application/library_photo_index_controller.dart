import "dart:async";
import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_photo_index.dart";
import "library_analysis_catalog.dart";
import "library_analysis_control.dart";
import "library_foreground_reads.dart";
import "library_photo_index_schedule.dart";
import "ports/library_photo_index_service.dart";

final libraryTextIndexProvider = Provider<LibraryPhotoIndexController?>(
  (_) => null,
);

final libraryQualityIndexProvider = Provider<LibraryPhotoIndexController?>(
  (_) => null,
);

class LibraryPhotoIndexController extends ChangeNotifier
    implements LibraryAnalysisControl, LibraryBackgroundAnalysis {
  LibraryPhotoIndexController(
    this._service,
    this.kind,
    LibraryForegroundReads foreground,
  ) {
    _admission = LibraryPhotoIndexSchedule(
      foreground,
      start: () => _operations.run(_start),
      read: (job) => unawaited(_operations.run(() => _read(job))),
    );
  }

  final LibraryPhotoIndexService _service;
  final LibraryPhotoIndex kind;
  late final LibraryPhotoIndexSchedule _admission;
  LibraryIndexJob? _job;
  LibraryIndexProgress _status = const LibraryIndexProgress(
    LibraryIndexStage.off,
  );
  @override
  LibraryIndexProgress get status => _status;
  late final _operations = _IndexOperations(_execute);
  Timer? _cooldown;
  String? _priority;
  bool _enabled = false;
  bool _bundled = false;
  bool _checked = false;
  bool get _closed => _operations.closed;
  bool _suspended = false;
  bool _changed = false;
  bool _install = false;
  bool _download = false;
  Object? _packageCheck;
  bool get downloading =>
      _download && (_install || status.stage == LibraryIndexStage.stopping);

  Future<void> requestEnable({
    required VoidCallback showDownload,
    bool retry = false,
  }) async {
    if (_closed || _packageCheck != null) return;
    if (downloading) {
      showDownload();
      return;
    }
    if (_install || _job != null) return;
    final check = _packageCheck = Object();
    try {
      final missing =
          !bundled &&
          (kind == LibraryPhotoIndex.text ||
              kind == LibraryPhotoIndex.people) &&
          await _service.needsDownload(kind);
      if (_packageCheck != check || _install || _job != null) return;
      if (missing) {
        showDownload();
        return;
      }
      await enable(retry: retry);
    } on Object {
      if (_packageCheck == check) _publish(status.at(LibraryIndexStage.failed));
    } finally {
      if (_packageCheck == check) _packageCheck = null;
    }
  }

  bool _retry = false;
  int _erased = 0;
  bool get enabled => _enabled;
  @override
  bool get automatic => _requested;
  bool get bundled => _bundled;
  @override
  bool get checked => _checked;
  int get erased => _erased;
  bool get _blocked => _suspended || _cooldown?.isActive == true;
  bool get _requested => _enabled || _install;

  // A resource notification does not create more work or authorize a retry.
  bool get _needsResume =>
      _requested &&
      switch (status.stage) {
        LibraryIndexStage.finished => _changed || _priority != null,
        LibraryIndexStage.failed => false,
        _ => true,
      };

  void _publish(LibraryIndexProgress value) {
    if (_closed) return;
    _status = value;
    notifyListeners();
  }

  Future<void> _execute(_IndexWork work) async {
    try {
      try {
        await work();
      } on Object {
        await _retire();
        rethrow;
      }
    } on Object {
      _checked = true;
      _install = false;
      _publish(status.at(LibraryIndexStage.failed));
    }
  }

  Future<void> _loadConfiguration() async {
    final config = await _service.configuration(kind);
    _enabled = config.enabled;
    _bundled = config.bundled;
    _checked = true;
  }

  Future<void> restore() => _operations.run(() async {
    if (_checked) return;
    await _loadConfiguration();
    _publish(status);
    if (_enabled) _schedule(const Duration(milliseconds: 900));
  });

  @override
  Future<void> inspect() => _operations.inspect(() async {
    if (_job != null || _install) return;
    await _loadConfiguration();
    final value = await _service.counts(kind);
    _publish(value.at(status.stage));
    if (_enabled &&
        !_admission.hasPending &&
        status.stage == LibraryIndexStage.off) {
      _schedule(Duration.zero);
    }
  });

  @override
  Future<void> enable({bool retry = false, bool download = false}) {
    _packageCheck = null;
    return _operations.run(() async {
      if (_job != null) return;
      _admission.cancel();
      _download = download && !bundled;
      _install = true;
      _retry = retry;
      _checked = true;
      _publish(status.at(LibraryIndexStage.preparing));
      await _start();
    });
  }

  @override
  Future<void> disable({bool clear = false}) {
    _packageCheck = null;
    return _operations.run(() async {
      _admission.cancel();
      _install = false;
      _retry = false;
      _priority = null;
      _publish(status.at(LibraryIndexStage.stopping));
      await _retire();
      await _service.disable(kind, clear: clear);
      _enabled = false;
      if (clear) _erased++;
      final value = clear
          ? const LibraryIndexProgress(LibraryIndexStage.off)
          : await _service.counts(kind);
      _publish(value.at(LibraryIndexStage.off));
    });
  }

  Future<void> prioritize(String location) => _operations.run(() async {
    final job = _job;
    if (job != null) {
      await job.prioritize(location);
      return;
    }
    _priority = location;
    if (_requested && status.stage != LibraryIndexStage.failed) {
      _schedule(Duration.zero);
    }
  });

  Future<LibraryPhotoText?> text(String location, BigInt generation) =>
      _service.text(location, generation);

  void acceptCatalog(LibraryAnalysisWork? previous, LibraryAnalysisWork next) {
    if (_closed) return;
    _admission.setCatalogBusy(next.isBusy);
    if (previous != null && previous.revision != next.revision) {
      catalogChanged();
    }
  }

  void catalogChanged() {
    _operations.invalidateInspection();
    if (_closed || !_requested || status.stage == LibraryIndexStage.failed) {
      return;
    }
    _changed = true;
    if (_job == null && !_admission.hasPending) {
      _schedule(const Duration(seconds: 2));
    }
  }

  @override
  void setSuspended(bool value) {
    if (_suspended == value || _closed) return;
    _suspended = value;
    if (value) {
      _pause();
    } else if (_needsResume) {
      _schedule(const Duration(seconds: 1));
    }
  }

  @override
  void memoryPressure() {
    if (_closed) return;
    _cooldown?.cancel();
    _cooldown = Timer(const Duration(seconds: 20), () {
      if (_needsResume) _schedule(Duration.zero);
    });
    _pause();
  }

  void _pause() {
    _admission.cancel();
    unawaited(
      _operations.run(() async {
        if (!_needsResume) return;
        await _retire();
        _publish(status.at(LibraryIndexStage.waiting));
        if (!_blocked) _schedule(Duration.zero);
      }),
    );
  }

  void _schedule(Duration delay) {
    if (_closed || _blocked || !_requested || _job != null) return;
    _admission.startAfter(delay);
  }

  Future<void> _start() async {
    if (!_needsResume || _job != null || _closed) return;
    if (_blocked || _admission.foregroundBusy) {
      _publish(status.at(LibraryIndexStage.waiting));
      if (!_blocked && !_closed) _admission.waitForIdle();
      return;
    }
    _changed = false;
    final job = await _service.start(
      kind,
      enable: _install,
      download: _install && _download,
      retry: _retry,
    );
    _job = job;
    _retry = false;
    if (_priority case final id?) {
      _priority = null;
      await job.prioritize(id);
    }
    await _read(job);
  }

  Future<void> _read(LibraryIndexJob job) async {
    if (_closed || !identical(job, _job)) return;
    final busy = _admission.foregroundBusy;
    var progress = await job.progress(foregroundBusy: busy);
    if (_closed) return;
    // A job can fail before its first catalog read. Its initial zeroes do
    // not replace counts from the previous pass.
    if (progress.total == 0 &&
        progress.cursor == 0 &&
        (progress.stage == LibraryIndexStage.preparing ||
            progress.stage == LibraryIndexStage.failed)) {
      progress = status.at(progress.stage);
    }
    if (progress.stage == LibraryIndexStage.reading ||
        progress.stage == LibraryIndexStage.finished ||
        progress.stage == LibraryIndexStage.waiting) {
      _enabled = true;
      _install = false;
    }
    if (progress.active && progress.stage != LibraryIndexStage.waiting) {
      if (!_sameProgress(status, progress)) _publish(progress);
      if (!_closed && !_blocked) _admission.poll(job, yielded: busy);
      return;
    }
    await _retire();
    _install = false;
    if (progress.stage == LibraryIndexStage.off) _enabled = false;
    _publish(progress);
    if (progress.stage == LibraryIndexStage.waiting) {
      _schedule(const Duration(seconds: 10));
    } else if (progress.stage == LibraryIndexStage.finished && _changed) {
      _schedule(const Duration(seconds: 2));
    }
  }

  Future<void> _retire() async {
    _admission.cancel();
    final job = _job;
    if (job == null) return;
    try {
      await job.close();
    } finally {
      _job = null;
    }
  }

  Future<void> close() {
    _packageCheck = null;
    _cooldown?.cancel();
    _admission.dispose();
    return _operations.close(_retire);
  }
}

bool _sameProgress(LibraryIndexProgress previous, LibraryIndexProgress next) =>
    previous.stage == next.stage &&
    previous.completed == next.completed &&
    previous.skipped == next.skipped &&
    previous.total == next.total &&
    previous.cursor == next.cursor &&
    previous.hasRecords == next.hasRecords &&
    previous.downloaded == next.downloaded &&
    previous.packageSize == next.packageSize &&
    mapEquals(previous.qualityCounts, next.qualityCounts);

typedef _IndexWork = Future<void> Function();

/// Keep writer retirement ordered and share only adjacent reads of the same catalog.
class _IndexOperations {
  _IndexOperations(this._execute);

  final Future<void> Function(_IndexWork) _execute;
  Future<void> _tail = Future.value();
  Future<void>? _inspection;
  bool _closed = false;

  bool get closed => _closed;

  void invalidateInspection() => _inspection = null;

  Future<void> inspect(_IndexWork work) {
    final pending = _inspection;
    if (pending != null) return pending;
    final read = run(work);
    _inspection = read;
    return read.whenComplete(() {
      if (identical(_inspection, read)) _inspection = null;
    });
  }

  Future<void> run(_IndexWork work) {
    if (_closed) return _tail;
    invalidateInspection();
    return _tail = _tail.then((_) async {
      if (!_closed) await _execute(work);
    });
  }

  Future<void> close(_IndexWork retire) {
    if (_closed) return _tail;
    _closed = true;
    invalidateInspection();
    return _tail = _tail.whenComplete(retire);
  }
}
