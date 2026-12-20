import "package:flutter_riverpod/flutter_riverpod.dart";

enum LibraryWorkspace {
  gallery,
  albums,
  duplicates,
  quality,
  review,
  fileHistory,
  settings;

  bool get isBrowsing =>
      this == gallery || this == albums || this == quality || this == review;

  bool get isOrganizeTool =>
      this == review || this == quality || this == fileHistory;

  bool get showsWorkbenchPanels => isBrowsing || this == fileHistory;

  LibraryWorkspace get railDestination => isOrganizeTool ? duplicates : this;
}

final libraryWorkbenchControllerProvider =
    NotifierProvider<LibraryWorkbenchController, LibraryWorkspace>(
      LibraryWorkbenchController.new,
    );

class LibraryWorkbenchController extends Notifier<LibraryWorkspace> {
  @override
  LibraryWorkspace build() => LibraryWorkspace.gallery;

  void select(LibraryWorkspace destination) {
    state = destination;
  }
}
