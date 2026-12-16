import "dart:async";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/misc.dart";
import "../../features/library/adapters/rust/rust_library_photo_index.dart";
import "../../features/library/application/library_controller.dart";
import "../../features/library/application/library_foreground_reads.dart";
import "../../features/library/application/library_photo_index_controller.dart";
import "../../features/library/domain/library_photo_index.dart";

class LibraryPhotoIndexBindings {
  final text = LibraryPhotoIndexController(
    const RustLibraryPhotoIndex(),
    LibraryPhotoIndex.text,
    libraryForegroundReads,
  );
  ProviderSubscription<BigInt?>? _changes;
  List<Override> get overrides => [
    libraryTextIndexProvider.overrideWithValue(text),
  ];
  List<ProviderListenable<Object?>> get requirements => [
    libraryTextIndexProvider,
  ];
  void attach(ProviderContainer container) {
    _changes = container.listen(
      libraryControllerProvider.select((state) => state.catalogRevision),
      (_, _) => text.catalogChanged(),
    );
    unawaited(text.restore());
  }

  Future<void> close() async {
    _changes?.close();
    await text.close();
    text.dispose();
  }
}
