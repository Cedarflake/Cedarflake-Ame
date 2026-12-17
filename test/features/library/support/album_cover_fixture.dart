import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";

class AlbumCoverFixture extends LibraryController {
  @override
  LibraryState build() => const LibraryState();
  @override
  LibraryAsset resolvePreview(LibraryAsset asset) => asset;
  @override
  Stream<void> watchPreview(String locationId) => const Stream.empty();
}
