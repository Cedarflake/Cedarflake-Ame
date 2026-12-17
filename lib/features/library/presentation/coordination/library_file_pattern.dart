/// Field order and separators have independent positions. Moving a field cannot
/// change the destination depth or the punctuation inside a composite date.
class LibraryFilePattern {
  LibraryFilePattern._(List<String> fields, List<String> separators)
    : fields = List.unmodifiable(fields),
      separators = List.unmodifiable(separators),
      assert(separators.length == (fields.isEmpty ? 0 : fields.length - 1));

  static const date = "[YYYY]-[MM]-[DD]";
  static const sequence = "[NNN]";
  static const original = "[name]";
  static const numberedDate = "${date}_$sequence";
  static const yearMonth = "[YYYY]/[MM]";
  static const maxLevels = 8;
  static const maxDigits = 8;
  static const _digits = "N{1,$maxDigits}";
  static const _naming = "name|abc|ABC|$_digits";
  static final _symbols = RegExp(
    "${RegExp.escape(date)}|\\[(?:YYYY|MM|DD|source|album|category|$_naming)\\]",
  );
  static final number = RegExp("^\\[$_digits\\]\$");
  static final _nameField = RegExp("\\[(?:$_naming)\\]");
  static bool hasNameField(String pattern) => _nameField.hasMatch(pattern);
  static final _invalid = RegExp(r'[\x00-\x1f<>:"/\\|?*\[\]]');
  static bool validLiteral(String text) =>
      text.isNotEmpty && !_invalid.hasMatch(text);

  final List<String> fields;
  final List<String> separators;
  int get depth => fields.isEmpty ? 0 : 1 + separators.where(isLevel).length;
  static bool isLevel(String s) => s == "/" || s == r"\";
  String get pattern => [
    for (final (i, value) in fields.indexed) ...[
      if (i > 0) separators[i - 1],
      value,
    ],
  ].join();

  factory LibraryFilePattern.parse(String pattern) {
    final fields = <String>[];
    final separators = <String>[];
    var next = "";
    void push(String field) {
      if (fields.isNotEmpty) separators.add(next);
      fields.add(field);
      next = "";
    }

    void component(String part) {
      final tokens = _symbols.allMatches(part);
      if (tokens.isEmpty) {
        push(part);
        return;
      }
      int offset = 0;
      for (final token in tokens) {
        final gap = part.substring(offset, token.start);
        if (offset == 0 && gap.isNotEmpty) {
          final split = gap.length > 1 && "_-. ".contains(gap[gap.length - 1])
              ? gap.length - 1
              : gap.length;
          push(gap.substring(0, split));
          next = gap.substring(split);
        } else if (offset > 0) {
          next = gap;
        }
        push(token.group(0)!);
        offset = token.end;
      }
      if (offset < part.length) {
        final suffix = part.substring(offset);
        final split = suffix.length > 1 && "_-. ".contains(suffix[0]) ? 1 : 0;
        next = suffix.substring(0, split);
        push(suffix.substring(split));
      }
    }

    if (pattern.isNotEmpty) {
      var start = 0;
      for (final level in RegExp(r"[/\\]").allMatches(pattern)) {
        component(pattern.substring(start, level.start));
        next = level.group(0)!;
        start = level.end;
      }
      component(pattern.substring(start));
    }
    return LibraryFilePattern._(fields, separators);
  }

  LibraryFilePattern append(String value, {required bool rename}) =>
      LibraryFilePattern._(
        [...fields, value],
        [
          ...separators,
          if (fields.isNotEmpty) rename || depth >= maxLevels ? "_" : "/",
        ],
      );

  LibraryFilePattern replace(int position, String field) =>
      LibraryFilePattern._([...fields]..[position] = field, separators);
  LibraryFilePattern connect(int position, String value) =>
      LibraryFilePattern._(fields, [...separators]..[position] = value);
  LibraryFilePattern move(int position, int to) {
    final values = [...fields];
    values.insert(to, values.removeAt(position));
    return LibraryFilePattern._(values, separators);
  }

  LibraryFilePattern remove(int position) {
    final joins = [...separators];
    if (joins.isNotEmpty) {
      // Preserve the parent folder when removing the first field of a level.
      final leading =
          position == 0 ||
          position < joins.length && isLevel(joins[position - 1]);
      joins.removeAt(leading ? position : position - 1);
    }
    return LibraryFilePattern._([...fields]..removeAt(position), joins);
  }
}
