import "dart:convert";
import "dart:io";

import "package:cedarflake_ame/features/library/application/library_file_templates.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_file_pattern.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the editor recognizes the native template fields and limits", () {
    final contract =
        jsonDecode(
              File(
                "rust/test_support/file_template_contract.json",
              ).readAsStringSync(encoding: utf8),
            )
            as Map<String, Object?>;
    for (final key in ["folderFields", "nameFields"]) {
      for (final field in (contract[key] as List<Object?>).cast<String>()) {
        final draft = LibraryFilePattern.parse("x${field}y");
        expect(draft.fields, ["x", field, "y"]);
        expect(LibraryFilePattern.hasNameField(field), key == "nameFields");
      }
    }
    final digits = contract["maxDigits"]! as int;
    expect(LibraryFilePattern.number.hasMatch("[${"N" * digits}]"), isTrue);
    expect(
      LibraryFilePattern.number.hasMatch("[${"N" * (digits + 1)}]"),
      isFalse,
    );
    final max = contract["maxLevels"]! as int;
    final levels = List.filled(max - 1, "x").join("/");
    final full = LibraryFilePattern.parse(levels).append("a", rename: false);
    expect(full.depth, max);
    expect(full.append("b", rename: false).depth, max);
    expect(LibraryFileTemplates.maxPatternBytes, contract["maxBytes"]);
  });

  test(
    "joining changes only one gap and preserves date and folder components",
    () {
      final date = LibraryFilePattern.parse(LibraryFilePattern.numberedDate);
      final draft = date.append("旅", rename: true).move(2, 0).connect(1, "-");
      expect(draft.pattern, "旅_[YYYY]-[MM]-[DD]-[NNN]");
      expect(
        draft.connect(0, "").replace(2, "[abc]").pattern,
        "旅[YYYY]-[MM]-[DD]-[abc]",
      );
      final archive = LibraryFilePattern.parse("旅/[YYYY]-[MM]/[name]");
      expect(archive.depth, 3);
      expect(archive.remove(1).pattern, "旅/[MM]/[name]");
      expect(archive.connect(1, "/").depth, 4);
      expect(archive.remove(0).pattern, "[YYYY]-[MM]/[name]");
    },
  );

  test(
    "manual edits and composed patterns round trip without altering literals",
    () {
      for (final pattern in [
        "",
        "旅_[YYYY]-[MM]-[DD]_[NNN]",
        "[ABC] [abc]",
        "[name] -- draft [NN]",
        r"旅\[album]\[name]",
        "[category]/作品_[YYYY].[MM]/原图",
        "[name][source]",
        "../[name]",
        "/a//",
      ]) {
        expect(LibraryFilePattern.parse(pattern).pattern, pattern);
      }
      expect(LibraryFilePattern.validLiteral("./[source]"), isFalse);
      expect(LibraryFilePattern.validLiteral(r"..\x"), isFalse);
      expect(LibraryFilePattern.validLiteral(" - "), isTrue);
    },
  );
}
