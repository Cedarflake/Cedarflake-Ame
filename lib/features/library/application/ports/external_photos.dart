import "../../domain/library_asset.dart";
import "library_source_reader.dart";

abstract interface class ExternalPhotos {
  Future<ExternalPhoto> inspect(String path);
  Future<ViewerNeighbors> neighbors(String path);
}

typedef ExternalPhoto = ({LibraryAsset asset, LibrarySourceReader source});

class ViewerNeighbors {
  const ViewerNeighbors({
    required this.paths,
    required this.firstIndex,
    required this.total,
    required this.selected,
  });

  final List<String> paths;
  final int firstIndex;
  final int total;
  final int selected;
}
