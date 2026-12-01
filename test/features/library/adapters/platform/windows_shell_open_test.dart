import "dart:io";

import "package:cedarflake_ame/features/library/adapters/platform/windows_shell_open.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final actions = {
    "default application": openWindowsFileWithDefaultApplication,
    "application chooser": chooseWindowsApplicationForFile,
  };
  for (final action in actions.entries) {
    group(action.key, () {
      test("rejects empty and embedded-null paths before launching", () async {
        for (final path in ["", "C:\\fixture\\one.png\u0000two.png"]) {
          await expectLater(action.value(path), throwsArgumentError);
        }
      });

      test(
        "rejects missing files and directories before showing Shell UI",
        () async {
          final temporary = await Directory.systemTemp.createTemp(
            "ame-shell-open-",
          );
          addTearDown(() => temporary.delete(recursive: true));
          final directory = await Directory(
            "${temporary.path}\\图片 sample",
          ).create();
          final cases = {
            "${directory.path}\\missing.png": "80070002",
            directory.path: "8007010b",
          };
          for (final entry in cases.entries) {
            await expectLater(
              action.value(entry.key),
              throwsA(
                isA<PlatformException>()
                    .having(
                      (error) => error.code,
                      "code",
                      "windows_shell_open_failed",
                    )
                    .having((error) => error.details, "native failure", {
                      "hresult": entry.value,
                    }),
              ),
            );
          }
          expect(directory.existsSync(), isTrue);
        },
      );
    }, skip: !Platform.isWindows);
  }
}
