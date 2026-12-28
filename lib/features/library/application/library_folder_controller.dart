import "package:flutter_riverpod/flutter_riverpod.dart";

import "../domain/library_folder_models.dart";
import "library_catalog.dart";
import "ports/library_catalog.dart";
import "library_controller.dart";
import "library_folder_root_loader.dart";
import "library_folder_tree.dart";

export "library_folder_tree.dart";

class LibraryFolderController extends Notifier<LibraryFolderTreeState> {
  @override
  LibraryFolderTreeState build() {
    final rootLoader = LibraryFolderRootLoader(
      (revision, rootId) => loadBranch(
        catalogRevision: revision,
        rootId: rootId,
        parentRelativePath: "",
      ),
    );
    ref.onDispose(rootLoader.dispose);
    final sources = libraryControllerProvider.select(
      (library) => (roots: library.roots, revision: library.catalogRevision),
    );
    ref.listen(sources, (previous, current) {
      final next = state.retainRoots(
        current.roots.map((root) => root.id).toSet(),
      );
      final revision = current.revision;
      if (revision == null) {
        state = next;
        return;
      }
      state = next.invalidate(revision);
      rootLoader.refresh(revision, current.roots.map((root) => root.id));
    });
    final initial = ref.read(sources);
    final revision = initial.revision;
    if (revision != null) {
      rootLoader.refresh(revision, initial.roots.map((root) => root.id));
    }
    return const LibraryFolderTreeState();
  }

  Future<void> loadBranch({
    required BigInt catalogRevision,
    required String rootId,
    required String parentRelativePath,
    bool loadMore = false,
    bool force = false,
  }) async {
    final roots = ref.read(libraryControllerProvider).roots;
    if (!roots.any((root) => root.id == rootId)) {
      return;
    }
    final invalidationRevision = state.revision;
    if (invalidationRevision != null &&
        catalogRevision < invalidationRevision) {
      return;
    }
    state = state.invalidate(catalogRevision);
    final key = LibraryFolderBranchKey(
      rootId: rootId,
      parentRelativePath: parentRelativePath,
    );
    final current = state.branches[key] ?? const LibraryFolderBranch();
    final hasCurrentWindow =
        current.hasLoaded &&
        current.revision != null &&
        current.revision! >= catalogRevision;
    if (current.isLoading ||
        (!force &&
            !loadMore &&
            hasCurrentWindow &&
            current.errorMessage == null)) {
      return;
    }
    if (loadMore &&
        hasCurrentWindow &&
        current.nextCursor == null &&
        current.errorMessage == null) {
      return;
    }
    final after = loadMore && hasCurrentWindow ? current.nextCursor : null;

    final pending = current.copyWith(isLoading: true, errorMessage: null);
    state = state.replaceBranch(key, pending);
    try {
      final page = await ref
          .read(libraryFolderCatalogProvider)
          .loadFolderPage(
            rootId: rootId,
            parentRelativePath: parentRelativePath,
            maxItems: libraryFolderWindow,
            after: after,
          );
      if (!_ownsLoading(key, pending, catalogRevision)) {
        return;
      }
      if (page.revision < catalogRevision ||
          (current.revision != null && page.revision < current.revision!)) {
        throw const LibraryCatalogFailure(
          code: "catalog_folder_revision_changed",
          message: "The library revision changed.",
        );
      }
      if (page.rootId != rootId ||
          page.parentRelativePath != parentRelativePath) {
        throw const LibraryCatalogFailure(
          code: "catalog_folder_scope_changed",
          message: "The folder scope changed.",
        );
      }
      final shouldAppend =
          page.disposition == LibraryFolderPageDisposition.append;
      if (shouldAppend &&
          (after == null || page.revision != current.revision)) {
        throw const LibraryCatalogFailure(
          code: "catalog_folder_page_inconsistent",
          message: "The folder page revision was inconsistent.",
        );
      }
      final cursor = page.nextCursor;
      if (cursor != null &&
          (cursor.revision != page.revision ||
              cursor.rootId != rootId ||
              cursor.parentRelativePath != parentRelativePath)) {
        throw const LibraryCatalogFailure(
          code: "catalog_folder_cursor_inconsistent",
          message: "The folder cursor did not match the requested scope.",
        );
      }
      state = state.publishPage(key, page);
    } on Object catch (error) {
      if (!_ownsLoading(key, pending, catalogRevision)) {
        return;
      }
      state = state.replaceBranch(
        key,
        current.copyWith(
          isLoading: false,
          hasLoaded: current.hasLoaded,
          errorMessage: error.toString(),
        ),
      );
    }
  }

  bool _ownsLoading(
    LibraryFolderBranchKey key,
    LibraryFolderBranch pending,
    BigInt revision,
  ) =>
      ref.mounted &&
      state.revision == revision &&
      identical(state.branches[key], pending);
}

final libraryFolderControllerProvider =
    NotifierProvider<LibraryFolderController, LibraryFolderTreeState>(
      LibraryFolderController.new,
    );
