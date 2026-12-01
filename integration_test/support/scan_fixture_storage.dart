import "dart:io";

Directory get scanFixtureStorage {
  final path = Platform.environment["CEDARFLAKE_AME_TEST_STORAGE_ROOT"];
  if (path == null || path.isEmpty) {
    throw StateError(
      "Run scan integration through integration_test_windows.ps1",
    );
  }
  return Directory(path);
}
