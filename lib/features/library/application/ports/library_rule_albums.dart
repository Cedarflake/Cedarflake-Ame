import "../../domain/library_gallery_collection.dart";
import "../../domain/library_rule_albums.dart";

abstract interface class LibraryRuleStore {
  Future<List<LibraryRuleAlbum>> list({BigInt? before});
  Future<LibraryRuleCriteria> resolve(LibraryRuleAlbum item);
  Future<LibraryRuleAlbum> save({
    required String name,
    required LibraryRuleCriteria criteria,
    LibraryRuleAlbum? previous,
  });
  Future<void> remove(LibraryRuleAlbum item);
}
