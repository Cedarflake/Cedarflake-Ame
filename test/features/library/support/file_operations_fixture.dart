import "package:cedarflake_ame/features/library/application/ports/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_file_operations.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";

LibraryFilesAtLocations singlePhotoSelection() => LibraryFilesAtLocations([
  LibraryOrganizationTarget(
    assetId: "asset",
    locationId: "location",
    sourceGeneration: BigInt.one,
  ),
]);

class FileOperationsFixture implements LibraryFileOperations {
  final selections = <LibraryFileSelection>[];
  final appendedGroups = <List<LibraryCleanupGroup>>[];
  final appendedIds = <List<String>>[];
  final appendedLocations = <List<LibraryOrganizationTarget>>[];
  LibraryFileSelectionSummary summary = const LibraryFileSelectionSummary(
    1,
    20,
  );
  @override
  Future<List<LibraryFileExport>> exports({
    BigInt? before,
    int limit = 40,
  }) async => const [];
  @override
  Future<LibraryFileTask> writeReport(String batchId) =>
      throw UnimplementedError();
  final task = FileTaskFixture();
  final commands = <LibraryFileCommand>[];
  Future<List<LibraryFileNamingExample>> Function(String)? preview;
  Future<List<LibraryFileNamingExample>> Function(String, int, int)? page;
  List<LibraryFileRecord> records = [];
  bool readFailure = false;
  Future<LibraryFileSelectionDraft>? opening;
  @override
  Future<LibraryFileSelectionDraft> open(LibraryFileSelection selection) async {
    selections.add(selection);
    return opening ?? FileSelectionDraftFixture(this);
  }

  @override
  Future<LibraryFileTask> recover(
    List<BigInt> ids, {
    required bool continueMove,
    required LibraryFileStartAdmission admission,
  }) async {
    admission.ensureCanStart();
    return task;
  }

  @override
  Future<List<LibraryFileRecord>> history({
    BigInt? before,
    int limit = 40,
  }) async {
    if (readFailure) throw StateError("Record read failed");
    return records;
  }

  @override
  Future<void> openRecycleBin() async => throw UnimplementedError();
}

class FileSelectionDraftFixture implements LibraryFileSelectionDraft {
  FileSelectionDraftFixture(this.backend);
  final FileOperationsFixture backend;
  int closeCount = 0;
  bool failCancel = false;
  @override
  Future<void> appendIds(List<String> ids) async {
    backend.appendedIds.add(ids);
  }

  @override
  Future<void> appendGroups(List<LibraryCleanupGroup> groups) async {
    backend.appendedGroups.add(groups);
  }

  @override
  Future<void> appendLocations(
    List<LibraryOrganizationTarget> locations,
  ) async {
    backend.appendedLocations.add(locations);
  }

  @override
  Future<LibraryFileSelectionSummary> prepare() async => backend.summary;

  @override
  Future<List<LibraryFileNamingExample>> namingExamples(
    String template, {
    required bool rename,
    required int after,
    required int limit,
  }) =>
      backend.page?.call(template, after, limit) ??
      backend.preview?.call(template) ??
      Future.value([
        (
          sourcePath: "source.png",
          original: "photo.png",
          destination: template,
        ),
      ]);
  @override
  Future<LibraryFileTask> execute(
    String batchId,
    LibraryFileCommand command,
  ) async {
    backend.commands.add(command);
    return backend.task;
  }

  @override
  Future<LibraryFileProgress> progress() async =>
      const LibraryFileProgress(phase: LibraryFileTaskPhase.preparing);
  @override
  Future<void> cancel() async {
    if (failCancel) {
      throw const LibraryFileFailure("cancel_failed", "Closed transport");
    }
  }

  @override
  Future<void> close() async {
    closeCount++;
  }
}

class FileTaskFixture implements LibraryFileTask {
  Future<void>? closing;
  Future<void>? cancelling;
  bool cancelled = false;
  LibraryFileProgress result = const LibraryFileProgress(
    phase: LibraryFileTaskPhase.finished,
    total: 1,
    processed: 1,
  );
  @override
  Future<LibraryFileProgress> progress() async => result;
  @override
  Future<void> cancel() async {
    cancelled = true;
    await cancelling;
  }

  @override
  Future<void> close() async {
    await closing;
  }
}
