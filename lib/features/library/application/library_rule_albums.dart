import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_gallery_collection.dart";
import "ports/library_rule_albums.dart";

final libraryRuleStoreProvider = Provider<LibraryRuleStore?>((ref) {
  throw StateError("LibraryRuleStore must be bound during application startup");
});

final libraryRulePageProvider = FutureProvider.autoDispose
    .family<List<LibraryRuleAlbum>, BigInt?>((ref, before) async {
      final store = ref.watch(libraryRuleStoreProvider);
      if (store == null) return const [];
      return store.list(before: before);
    });
