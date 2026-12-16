import "package:flutter_riverpod/flutter_riverpod.dart";

enum LibraryWorkspace {
  gallery,
  albums,
  duplicates,
  review,
  settings;

  bool get isBrowsing => this == gallery || this == albums || this == review;

  LibraryWorkspace get railDestination => this == review ? duplicates : this;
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
