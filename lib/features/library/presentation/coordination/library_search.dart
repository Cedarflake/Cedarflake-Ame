import "dart:async";

import "package:material_ui/material_ui.dart";

import "../../application/library_query_update.dart";
import "../../application/library_semantic_search.dart";
import "../../application/ports/library_semantic_search.dart";
import "../../domain/library_models.dart";
import "../../domain/library_rule_albums.dart";
import "../../domain/library_semantic_search.dart";
import "../../domain/library_view_preferences.dart";

class LibrarySearch extends ChangeNotifier {
  LibrarySearch({
    required this.text,
    required this.readQuery,
    required this.publish,
    required this.onFailure,
    required this.supersedePublication,
    required this.allowContent,
    required this.onModeChanged,
    required LibrarySearchMode initialMode,
    LibrarySemanticSearch? service,
  }) : _lastEditingValue = text.value,
       _session = service == null
           ? null
           : LibrarySemanticSearchSession(service),
       _mode = service == null || text.text.isNotEmpty
           ? LibrarySearchMode.fileName
           : initialMode {
    text.addListener(_edited);
  }

  final TextEditingController text;
  final LibraryGalleryQuery Function() readQuery;
  final Future<LibraryQueryUpdateOutcome> Function(
    LibraryGalleryQuery query, {
    required bool preservePosition,
  })
  publish;
  final void Function(Object? error) onFailure;
  final VoidCallback supersedePublication;
  final bool Function() allowContent;
  final ValueChanged<LibrarySearchMode> onModeChanged;
  final LibrarySemanticSearchSession? _session;
  TextEditingValue _lastEditingValue;
  LibrarySearchMode _mode;
  LibrarySearchMode get selectedMode => _mode;
  LibrarySearchMode get mode => available ? _mode : LibrarySearchMode.fileName;
  bool wholeLibrary = false;
  bool loading = false;
  bool hasUpdates = false;
  Object? error;
  LibrarySemanticInput? _input;
  LibraryGalleryQuery? _scope;
  Object? _publication;
  Timer? _debounce;
  Timer? _poll;
  bool _polling = false;
  bool _disposed = false;
  int _generation = 0;

  bool get available => _session != null && allowContent();
  bool get active => _input != null || text.text.trim().isNotEmpty;
  LibraryRuleCriteria? get storable {
    if (loading || error != null || related) return null;
    final current = readQuery();
    final description = switch (_input) {
      LibrarySemanticDescription(:final text)
          when current.semanticResults != null =>
        text,
      _ => null,
    };
    if ((description ?? current.searchText).trim() != text.text.trim()) {
      return null;
    }
    return LibraryRuleCriteria.capture(current, description: description);
  }

  Future<void> openRule(Future<LibraryGalleryQuery> Function() resolve) async {
    cancelPending();
    final generation = _generation;
    late final LibraryGalleryQuery query;
    try {
      query = await resolve();
    } on Object {
      if (_isCurrent(generation)) rethrow;
      return;
    }
    if (!_isCurrent(generation)) return;
    final collection = query.collection;
    if (collection is LibraryRuleCollection && collection.description != null) {
      if (!available) throw const LibraryRuleFailure("rule_requires_content");
      adopt(query);
      _scope = query;
      _mode = LibrarySearchMode.content;
      _replaceText(collection.description!);
      await _search(query);
    } else {
      adopt(query);
      await _publish(query, preservePosition: false);
    }
  }

  bool get related => _input is LibrarySemanticReference;
  String? get referenceName => switch (_input) {
    LibrarySemanticReference(:final name) => name,
    _ => null,
  };

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  void _edited() {
    final value = text.value;
    final previous = _lastEditingValue;
    _lastEditingValue = value;
    if (value.text == previous.text && value.composing == previous.composing) {
      return;
    }
    _debounce?.cancel();
    cancelPending();
    error = null;
    onFailure(null);
    notifyListeners();
    if (_disposed ||
        (text.value.composing.isValid && !text.value.composing.isCollapsed)) {
      return;
    }
    _input = null;
    notifyListeners();
    _debounce = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(submit()),
    );
  }

  Future<void> submit() async {
    _debounce?.cancel();
    if (_disposed ||
        (text.value.composing.isValid && !text.value.composing.isCollapsed)) {
      return;
    }
    if (_input is! LibrarySemanticReference && text.text.trim().isEmpty) {
      await clear();
      return;
    }
    _scope ??= readQuery().copyWith(searchText: "", semanticResults: null);
    await _search(_effectiveScope());
  }

  LibraryGalleryQuery _effectiveScope() {
    final scope =
        _scope ?? readQuery().copyWith(searchText: "", semanticResults: null);
    return wholeLibrary
        ? scope.copyWith(
            collection: const LibraryGalleryCollection.library(),
            rootId: null,
            folderRelativePath: null,
            organizationQueue: null,
            newSinceAdmission: null,
          )
        : scope;
  }

  Future<LibraryQueryUpdateOutcome> _search(
    LibraryGalleryQuery scope, {
    bool preservePosition = false,
  }) async {
    cancelPending();
    final generation = _generation;
    error = null;
    loading = true;
    hasUpdates = false;
    notifyListeners();
    try {
      LibraryGalleryQuery query;
      if (mode == LibrarySearchMode.fileName &&
          _input is! LibrarySemanticReference) {
        query = scope.copyWith(searchText: text.text, semanticResults: null);
      } else {
        final input = _input ?? LibrarySemanticDescription(text.text);
        final result = await _session!.search(scope, input);
        if (!_isCurrent(generation) || result == null) {
          return LibraryQueryUpdateOutcome.superseded;
        }
        _input = input;
        final collection = scope.collection;
        query = scope.copyWith(
          searchText: "",
          semanticResults: result,
          collection:
              collection is LibraryRuleCollection &&
                  input is LibrarySemanticDescription
              ? LibraryRuleCollection(
                  collection.album,
                  collection.source,
                  input.text,
                )
              : collection,
        );
      }
      if (!_isCurrent(generation)) {
        return LibraryQueryUpdateOutcome.superseded;
      }
      final retainsLiteralSearch =
          query.semanticResults == null && readQuery().semanticResults == null;
      final outcome = await _publish(
        query,
        preservePosition: preservePosition || retainsLiteralSearch,
      );
      if (!_isCurrent(generation)) return LibraryQueryUpdateOutcome.superseded;
      if (outcome == LibraryQueryUpdateOutcome.applied) {
        _poll?.cancel();
        if (query.semanticResults != null) {
          _watchIndex();
        }
        onFailure(null);
      }
      return outcome;
    } on Object catch (failure) {
      if (!_isCurrent(generation)) return LibraryQueryUpdateOutcome.superseded;
      error = failure;
      onFailure(failure);
      return LibraryQueryUpdateOutcome.failed;
    } finally {
      if (_isCurrent(generation)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _watchIndex() {
    _poll?.cancel();
    _poll = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(_pollIndex()),
    );
  }

  Future<void> _pollIndex() async {
    if (_polling || _disposed || _session == null) return;
    _polling = true;
    final generation = _generation;
    try {
      final status = await _session.service.indexStatus();
      if (!_isCurrent(generation) || status == null) return;
      final results = readQuery().semanticResults;
      if (results != null) {
        final catalogRevision = status.catalogRevision;
        final changed =
            status.featureGeneration > results.featureGeneration ||
            (catalogRevision != null &&
                catalogRevision > results.catalogRevision);
        if (status.blocked && error == null) {
          error = LibrarySemanticIndexFailure(status.issueCode);
          onFailure(error);
          notifyListeners();
        }
        if (changed != hasUpdates) {
          hasUpdates = changed;
          notifyListeners();
        }
      }
    } on Object catch (failure) {
      if (_isCurrent(generation) && error == null) {
        error = failure;
        onFailure(failure);
        notifyListeners();
      }
    } finally {
      _polling = false;
    }
  }

  Future<LibraryQueryUpdateOutcome> changeScope(
    LibraryGalleryQuery query,
  ) async {
    _scope = query.copyWith(searchText: "", semanticResults: null);
    wholeLibrary = false;
    return active
        ? _search(_scope!)
        : _publish(_scope!, preservePosition: false);
  }

  Future<LibraryQueryUpdateOutcome> changeFilters(LibraryGalleryQuery query) {
    _scope = (_scope ?? query).copyWith(
      metadataFilter: query.metadataFilter,
      includeDescendants: query.includeDescendants,
      duplicateMode: query.duplicateMode,
      groupFilter: query.groupFilter,
      searchText: "",
      semanticResults: null,
    );
    return active
        ? _search(_effectiveScope(), preservePosition: true)
        : _publish(_effectiveScope(), preservePosition: true);
  }

  /// A review read can finish after the user has started editing. Search's
  /// own publication already owns its text, original scope and polling.
  VoidCallback prepareAdoption(LibraryGalleryQuery query) {
    final generation = _generation;
    return () {
      if (!_isCurrent(generation) ||
          _publication != null ||
          _debounce?.isActive == true ||
          (text.value.composing.isValid && !text.value.composing.isCollapsed)) {
        return;
      }
      adopt(query);
    };
  }

  void adopt(LibraryGalleryQuery query) {
    cancelPending();
    _poll?.cancel();
    _scope = null;
    _input = null;
    wholeLibrary = false;
    error = null;
    onFailure(null);
    hasUpdates = false;
    if (query.collection case LibraryRuleCollection(
      description: final description?,
    ) when query.semanticResults != null) {
      _input = LibrarySemanticDescription(description);
      _watchIndex();
      _replaceText(description);
      _mode = LibrarySearchMode.content;
    } else {
      _replaceText(query.searchText);
      if (query.searchText.isNotEmpty) _mode = LibrarySearchMode.fileName;
    }
    notifyListeners();
  }

  void selectMode(LibrarySearchMode value) {
    if (value == LibrarySearchMode.content && !available) return;
    _mode = value;
    onModeChanged(value);
    _input = null;
    notifyListeners();
    unawaited(submit());
  }

  void selectScope(bool entire) {
    wholeLibrary = entire;
    notifyListeners();
    if (active) unawaited(submit());
  }

  void findRelated(LibraryAsset asset) {
    if (!available) return;
    _replaceText("");
    _input = LibrarySemanticReference((
      assetId: asset.assetId,
      locationId: asset.locationId,
      sourceGeneration: asset.sourceGeneration,
    ), asset.relativePath.replaceAll("\\", "/").split("/").last);
    _scope ??= readQuery().copyWith(searchText: "", semanticResults: null);
    unawaited(submit());
  }

  Future<void> dismissFailure(Object failure) async {
    if (_disposed ||
        loading ||
        !active ||
        !identical(error, failure) ||
        failure is LibrarySemanticIndexFailure) {
      return;
    }
    await clear();
  }

  Future<void> clear() async {
    cancelPending();
    final generation = _generation;
    _debounce?.cancel();
    _poll?.cancel();
    _input = null;
    error = null;
    hasUpdates = false;
    onFailure(null);
    final scope = _effectiveScope();
    _scope = null;
    _replaceText("");
    try {
      await _publish(
        scope.copyWith(searchText: "", semanticResults: null),
        preservePosition: readQuery().semanticResults == null,
      );
    } on Object catch (failure) {
      if (_isCurrent(generation)) {
        error = failure;
        onFailure(failure);
      }
    } finally {
      if (_isCurrent(generation)) notifyListeners();
    }
  }

  /// Navigation can be reversed before the replacement page is ready. Keep
  /// the current search attached to its published results until then.
  Future<LibraryQueryUpdateOutcome> leaveContent() async {
    cancelPending();
    final generation = _generation;
    final query = _effectiveScope().copyWith(
      searchText: "",
      semanticResults: null,
    );
    try {
      final result = await _publish(
        query,
        preservePosition: readQuery().semanticResults == null,
      );
      if (!_isCurrent(generation)) return LibraryQueryUpdateOutcome.superseded;
      if (result == LibraryQueryUpdateOutcome.applied) adopt(query);
      return result;
    } finally {
      if (_isCurrent(generation) && readQuery().semanticResults != null) {
        _watchIndex();
      }
    }
  }

  Future<LibraryQueryUpdateOutcome> _publish(
    LibraryGalleryQuery query, {
    required bool preservePosition,
  }) async {
    final owner = _publication = Object();
    try {
      return await publish(query, preservePosition: preservePosition);
    } finally {
      if (identical(_publication, owner)) _publication = null;
    }
  }

  void cancelPending({bool retireViewport = false}) {
    _generation += 1;
    _debounce?.cancel();
    _poll?.cancel();
    _session?.cancel();
    final publishing = _publication != null;
    _publication = null;
    if (publishing || retireViewport) supersedePublication();
    loading = false;
  }

  Future<void> retry() async {
    if (_disposed || loading) return;
    final recoverIndex =
        error != null && (mode == LibrarySearchMode.content || related);
    cancelPending();
    final generation = _generation;
    error = null;
    loading = true;
    hasUpdates = false;
    onFailure(null);
    notifyListeners();
    try {
      if (recoverIndex) {
        await _session?.service.retryIndex();
      }
      if (!_isCurrent(generation)) return;
      await _search(_effectiveScope(), preservePosition: true);
    } on Object catch (failure) {
      if (_isCurrent(generation)) {
        error = failure;
        onFailure(failure);
        notifyListeners();
      }
    } finally {
      if (_isCurrent(generation)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _replaceText(String value) {
    text.removeListener(_edited);
    text.text = value;
    _lastEditingValue = text.value;
    text.addListener(_edited);
  }

  @override
  void dispose() {
    _disposed = true;
    text.removeListener(_edited);
    _debounce?.cancel();
    _poll?.cancel();
    _session?.dispose();
    super.dispose();
  }
}
