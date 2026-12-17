import "../../domain/library_asset.dart";
import "../../domain/library_photo_index.dart";

/// A viewer request reads only the displayed file. It never enables library indexing.
abstract interface class ViewerTextReader {
  Future<ViewerTextRequest> openText(LibraryAsset asset);
}

typedef ViewerTextTransfer = ({int received, int total, bool ready});

abstract interface class ViewerTextRequest {
  Future<LibraryPhotoText> recognize({required bool install});
  Future<ViewerTextTransfer?> progress();
  Future<void> close();
}

class ViewerTextModelMissing implements Exception {
  const ViewerTextModelMissing();
}
