import "../../../../src/rust/api/rule_album.dart" as native;
import "../../../../src/rust/domain.dart" as rust;
import "../../../../src/rust/domain/rule_album.dart" as dto;
import "../../application/ports/library_rule_albums.dart";
import "../../domain/library_gallery_collection.dart";
import "../../domain/library_rule_albums.dart";
import "library_gallery_query_mapping.dart";

class RustLibraryRuleAlbums implements LibraryRuleStore {
  const RustLibraryRuleAlbums();

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on rust.ScanError catch (error) {
      throw LibraryRuleFailure(error.code);
    }
  }

  dto.RuleAlbumKey _key(LibraryRuleAlbum item) =>
      dto.RuleAlbumKey(id: item.id, revision: item.revision);
  LibraryRuleAlbum _entry(dto.RuleAlbum value) =>
      (id: value.key.id, revision: value.key.revision, name: value.name);

  @override
  Future<List<LibraryRuleAlbum>> list({BigInt? before}) => _call(
    () async => (await native.listRuleAlbums(
      before: before,
    )).map(_entry).toList(growable: false),
  );

  @override
  Future<LibraryRuleCriteria> resolve(LibraryRuleAlbum item) => _call(() async {
    final value = await native.resolveRuleAlbum(key: _key(item));
    return LibraryRuleCriteria(
      query: mapRustGalleryQuery(value.query),
      description: value.description,
    );
  });

  @override
  Future<LibraryRuleAlbum> save({
    required String name,
    required LibraryRuleCriteria criteria,
    LibraryRuleAlbum? previous,
  }) => _call(() async {
    final value = await native.saveRuleAlbum(
      previous: previous == null ? null : _key(previous),
      name: name,
      criteria: dto.RuleAlbumCriteria(
        query: mapLibraryGalleryQueryToRust(criteria.query),
        description: criteria.description,
      ),
    );
    return _entry(value);
  });

  @override
  Future<void> remove(LibraryRuleAlbum item) =>
      _call(() => native.removeRuleAlbum(key: _key(item)));
}
