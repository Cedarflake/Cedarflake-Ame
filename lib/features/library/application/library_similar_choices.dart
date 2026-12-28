import "package:flutter/foundation.dart";

import "../domain/library_similar_review.dart";
import "ports/library_similar_review.dart";

class LibrarySimilarChoices extends ChangeNotifier {
  LibrarySimilarChoices(this._service);
  final LibrarySimilarReview _service;
  static int _nextExclusion = 0;
  LibrarySimilarContext? _published;
  bool _saving = false;
  bool _disposed = false;
  Object? _error;

  bool get saving => _saving;
  bool get canWrite => !_disposed && !_saving && _published != null;
  Object? get error => _error;

  void admitMembers(LibrarySimilarContext context) => _published = context;

  void changeView() {
    _published = null;
    if (_disposed || _error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<LibrarySimilarDecision?> prefer(
    LibrarySimilarMember member,
    bool preferred,
  ) => _saveCurrent((context) => _service.prefer(context, member, preferred));

  Future<LibrarySimilarDecision?> ignore(bool ignored) =>
      _saveCurrent((context) => _service.ignore(context, ignored));

  Future<LibrarySimilarExclusionResult?> exclude(
    LibrarySimilarMember member,
  ) => _saveCurrent(
    (context) => _service.exclude(
      context,
      member,
      "similar-exclusion-${DateTime.now().microsecondsSinceEpoch}-${_nextExclusion++}",
    ),
  );

  Future<LibrarySimilarUndoResult?> undo(LibrarySimilarExclusion exclusion) =>
      _save(() => _service.undo(exclusion));

  Future<T?> _saveCurrent<T>(Future<T> Function(LibrarySimilarContext) write) {
    final context = _published;
    if (context == null) return Future.value();
    return _save(() => write(context));
  }

  Future<T?> _save<T>(Future<T> Function() write) async {
    if (_disposed || _saving) return null;
    // Passive reads leave the displayed revision usable. A write consumes it
    // until the member window admits the next decision and its matching rows.
    _published = null;
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      return await write();
    } on Object catch (error) {
      if (!_disposed) _error = error;
      return null;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
