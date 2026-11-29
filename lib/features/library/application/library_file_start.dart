import "../domain/library_file_operations.dart";
import "ports/library_file_operations.dart";

class LibraryFileStartControl implements LibraryFileStartAdmission {
  bool _cancelled = false;

  void cancel() => _cancelled = true;

  @override
  void ensureCanStart() {
    if (_cancelled) {
      throw const LibraryFileFailure(
        "file_operation_start_cancelled",
        "File operation was cancelled before submission",
      );
    }
  }
}
