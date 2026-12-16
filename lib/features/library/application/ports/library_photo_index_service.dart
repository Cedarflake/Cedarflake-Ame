import "../../domain/library_photo_index.dart";

abstract interface class LibraryPhotoIndexService {
  Future<LibraryIndexProgress> counts(LibraryPhotoIndex kind);
  Future<LibraryIndexConfiguration> configuration(LibraryPhotoIndex kind);
  Future<bool> needsDownload(LibraryPhotoIndex kind);
  Future<LibraryIndexJob> start(
    LibraryPhotoIndex kind, {
    required bool enable,
    bool download = false,
    required bool retry,
  });
  Future<void> disable(LibraryPhotoIndex kind, {required bool clear});
  Future<LibraryPhotoText?> text(String location, BigInt generation);
}

abstract interface class LibraryIndexJob {
  Future<LibraryIndexProgress> progress({required bool foregroundBusy});
  Future<void> prioritize(String location);
  Future<void> close();
}
