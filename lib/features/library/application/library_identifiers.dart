import "dart:math";

String newLibraryOperationId() => _randomId();

String newCustomCategoryId() => "custom-${_randomId()}";

String _randomId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, "0"),
  ).join();
}
