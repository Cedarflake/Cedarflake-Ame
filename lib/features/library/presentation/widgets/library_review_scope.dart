import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_menu_choice.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_catalog.dart";
import "../../application/library_controller.dart";
import "../../application/library_folder_controller.dart";
import "../../domain/library_models.dart";
import "library_folder_navigation_tile.dart";
import "library_navigation.dart";

typedef _Scope = ({LibraryGalleryQuery opening, String? root, String? path});

class LibraryReviewScope extends ConsumerWidget {
  const LibraryReviewScope({
    required this.label,
    required this.query,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final String label;
  final LibraryGalleryQuery query;
  final bool enabled;
  final ValueChanged<LibraryGalleryQuery> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roots = ref.watch(
      libraryControllerProvider.select((library) => library.roots),
    );
    final tree = ref.watch(libraryFolderControllerProvider);
    final menu = _ScopeMenu(context, query);
    final labels = [
      context.l10n.allImages,
      for (final root in roots) librarySourceName(root.displayPath),
    ];
    return AmePopupMenuButton<_Scope>(
      labels: labels,
      maximumHeight:
          6 * AmeMenuMetrics.itemHeight + AmeMenuMetrics.menuPadding.vertical,
      leadingIconWidth: _ScopeMenu.indicator(
        roots.any((root) => menu.expandable(tree, root.id)),
      ),
      items: [
        menu.choice(context.l10n.allImages),
        for (final root in roots)
          menu.choice(
            librarySourceName(root.displayPath),
            root: root.id,
            expandable: menu.expandable(tree, root.id),
          ),
      ],
      onSelected: (scope) {
        if (!enabled ||
            scope.opening != query ||
            ref.read(libraryControllerProvider).query != query) {
          return;
        }
        if (scope.root == query.rootId &&
            scope.path == query.folderRelativePath) {
          return;
        }
        onChanged(
          query.copyWith(
            rootId: scope.root,
            folderRelativePath: scope.path,
            includeDescendants: scope.path != null || query.includeDescendants,
          ),
        );
      },
      builder: (context, open) => AmeTooltip(
        message: context.l10n.labelAndValue(context.l10n.reviewScope, label),
        child: TextButton(
          key: const Key("review-scope"),
          onPressed: enabled ? open : null,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 164),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Symbols.arrow_drop_down_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScopeMenu {
  const _ScopeMenu(this.context, this.query);
  final BuildContext context;
  final LibraryGalleryQuery query;

  static double indicator(bool expandable) =>
      AmeMenuMetrics.selectionIndicatorSlotWidth +
      (expandable ? kMinInteractiveDimension : 0);

  bool expandable(LibraryFolderTreeState tree, String root) {
    final branch = tree.branch(root, "");
    return !branch.hasLoaded ||
        branch.folders.isNotEmpty ||
        branch.errorMessage != null;
  }

  PopupMenuEntry<_Scope> choice(
    String label, {
    String? root,
    String? path,
    bool expandable = false,
  }) {
    final scope = (opening: query, root: root, path: path);
    final key = ValueKey(
      root == null ? "review-scope-all" : "review-scope-$root/${path ?? ''}",
    );
    final entry = ameMenuChoice<_Scope>(
      key: key,
      value: scope,
      label: label,
      icon: root == null
          ? Symbols.photo_library_rounded
          : Symbols.folder_rounded,
      isSelected: query.rootId == root && query.folderRelativePath == path,
    );
    if (!expandable || root == null) return entry;
    return AmePopupSubmenuItem<_Scope>(
      key: key,
      value: scope,
      openLabel: context.l10n.labelAndValue(context.l10n.expandFolder, label),
      source: (publish) => _watch(root, path ?? "", publish),
      items: const [_loading],
      labels: const [],
      child: entry.child,
    );
  }

  static const _loading = PopupMenuItem<_Scope>(
    enabled: false,
    child: LibraryFolderLoadingTile(),
  );

  VoidCallback _watch(
    String root,
    String path,
    ValueChanged<AmeSubmenuPage<_Scope>> publish,
  ) {
    if (!context.mounted) return () {};
    final container = ProviderScope.containerOf(context, listen: false);
    final folders = container.read(libraryFolderControllerProvider.notifier);
    final branch = libraryFolderControllerProvider.select(
      (tree) => tree.branch(root, path),
    );
    final previous = <int>[];
    int start = 0;
    void load({bool more = false}) {
      final revision = container
          .read(libraryControllerProvider)
          .catalogRevision;
      if (revision == null) return;
      unawaited(
        folders.loadBranch(
          catalogRevision: revision,
          rootId: root,
          parentRelativePath: path,
          loadMore: more,
        ),
      );
    }

    void render(LibraryFolderBranch state) {
      if (!context.mounted) return;
      while (start > 0 && state.folders.length <= start && !state.isLoading) {
        start = previous.removeLast();
      }
      final rows = state.folders
          .skip(start)
          .take(libraryFolderWindow)
          .toList(growable: false);
      final end = start + rows.length;
      final more = state.folders.length > end || state.hasMore;
      final strings = context.l10n;
      final controls = start > 0 || state.errorMessage != null || more;
      final labels = [
        for (final row in rows) row.name,
        if (!state.hasLoaded || rows.isEmpty) strings.noFolder,
        if (controls) strings.showMoreFolders,
      ];
      final width = amePopupMenuContentWidth(
        context: context,
        labels: labels,
        leadingIconWidth: indicator(rows.any((row) => row.hasChildFolders)),
      );
      publish((
        width: width,
        items: [
          if (start > 0)
            PopupMenuItem<_Scope>(
              enabled: false,
              child: TextButton.icon(
                icon: const Icon(Symbols.arrow_upward_rounded),
                onPressed: () {
                  start = previous.removeLast();
                  render(container.read(branch));
                },
                label: Text(strings.previousPage),
              ),
            ),
          for (final row in rows)
            choice(
              row.name,
              root: root,
              path: row.relativePath,
              expandable: row.hasChildFolders,
            ),
          if (state.errorMessage != null)
            PopupMenuItem<_Scope>(
              enabled: false,
              child: LibraryFolderErrorTile(
                depth: 0,
                onRetry: () => load(more: state.hasLoaded),
              ),
            )
          else if (rows.isEmpty)
            state.isLoading || !state.hasLoaded
                ? _loading
                : PopupMenuItem<_Scope>(
                    enabled: false,
                    child: Text(strings.noFolder),
                  )
          else if (more)
            PopupMenuItem<_Scope>(
              enabled: false,
              child: LoadMoreLibraryFoldersTile(
                depth: 0,
                isLoading: state.isLoading,
                onPressed: () {
                  if (end == state.folders.length) {
                    load(more: true);
                  }
                  previous.add(start);
                  start = end;
                  render(container.read(branch));
                },
              ),
            ),
        ],
      ));
    }

    final subscription = container.listen(
      branch,
      (_, next) => render(next),
      fireImmediately: true,
    );
    load();
    return subscription.close;
  }
}
