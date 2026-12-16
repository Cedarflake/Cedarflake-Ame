import "package:flutter_riverpod/flutter_riverpod.dart";

enum LibraryWorkspace {
  gallery,
  albums,
  duplicates,
  quality,
  review,
  settings;

  bool get isBrowsing => this == gallery || this == albums || isOrganizeTool;

  bool get isOrganizeTool => this == review || this == quality;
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
