import "dart:convert";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "ports/library_file_template_store.dart";

final libraryFileTemplateStoreProvider = Provider<LibraryFileTemplateStore>(
  (_) => throw StateError("Missing file template preferences"),
);

/// Only patterns are reusable. A destination, selection or approved preview
/// always belongs to the file operation that opened the editor.
class LibraryFileTemplates {
  LibraryFileTemplates(this._store, {required this.rename});

  static const maxNameLength = 48;
  static const limit = 128;
  static const maxPatternBytes = 2048;
  final LibraryFileTemplateStore _store;
  final bool rename;
  Map<String, String> _entries = const {};
  Map<String, String> get entries => _entries;
  bool ready = false;

  static bool validName(String name) =>
      name.isNotEmpty &&
      name == name.trim() &&
      name.runes.length <= maxNameLength &&
      !RegExp(r"[\x00-\x1f\x7f]").hasMatch(name);

  static bool _bounded(String value) =>
      value.isNotEmpty &&
      !value.contains("\x00") &&
      utf8.encode(value).length <= maxPatternBytes;

  Future<void> load() async {
    final values = await _store.loadFileTemplates(rename: rename);
    if (values.length > limit ||
        values.entries.any(
          (entry) => !validName(entry.key) || !_bounded(entry.value),
        )) {
      throw const FormatException("Invalid saved file templates");
    }
    _entries = Map.unmodifiable(values);
    ready = true;
  }

  Future<void> save(String name, String pattern, {required bool replace}) {
    if (!ready ||
        !validName(name) ||
        !_bounded(pattern) ||
        _entries.containsKey(name) != replace ||
        (!replace && _entries.length >= limit)) {
      throw StateError("File template cannot be saved");
    }
    final rest = Map.of(_entries)..remove(name);
    return _write({name: pattern, ...rest});
  }

  Future<void> remove(String name) {
    if (!ready || !_entries.containsKey(name)) {
      throw StateError("Unknown file template");
    }
    return _write(Map.of(_entries)..remove(name));
  }

  Future<void> _write(Map<String, String> next) async {
    await _store.saveFileTemplates(next, rename: rename);
    _entries = Map.unmodifiable(next);
  }
}
