import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../domain/library_gallery_collection.dart";
import "library_workbench_metrics.dart";

class LibraryCollectionNavigation extends StatelessWidget {
  const LibraryCollectionNavigation({
    required this.collection,
    required this.isCompact,
    required this.onFavorites,
    super.key,
  });
  final LibraryGalleryCollection collection;
  final bool isCompact;
  final VoidCallback? onFavorites;

  @override
  Widget build(BuildContext context) {
    final selected = collection is LibraryFavoritesCollection;
    if (isCompact) {
      return AmeTooltip(
        message: context.l10n.favorites,
        child: IconButton(
          key: const Key("library-sidebar-favorites"),
          isSelected: selected,
          onPressed: onFavorites,
          icon: const Icon(Symbols.favorite_rounded),
        ),
      );
    }
    return LibraryCollectionTile(
      selected: selected,
      label: context.l10n.favorites,
      icon: Symbols.favorite_rounded,
      onTap: onFavorites,
      tileKey: const Key("library-sidebar-favorites"),
    );
  }
}

class LibraryCollectionPlaceholder extends StatelessWidget {
  const LibraryCollectionPlaceholder({
    required this.tileKey,
    required this.label,
    required this.icon,
    this.trailing,
    super.key,
  });

  final Key tileKey;
  final String label;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    key: tileKey,
    minTileHeight: LibraryWorkbenchMetrics.sidebarRowHeight,
    contentPadding: const EdgeInsets.only(left: 16, right: 4),
    minLeadingWidth: 24,
    horizontalTitleGap: 12,
    leading: Icon(icon, size: 24),
    title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: trailing,
  );
}

class LibraryCollectionTile extends StatelessWidget {
  const LibraryCollectionTile({
    required this.selected,
    required this.label,
    required this.icon,
    required this.onTap,
    this.tileKey,
    this.trailing,
    super.key,
  });
  final bool selected;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Key? tileKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: tileKey,
      trailing: trailing,
      selected: selected,
      selectedTileColor: AmeWorkbenchSurfaces.of(context).selection,
      selectedColor: AmeWorkbenchSurfaces.of(context).onSelection,
      shape: LibraryWorkbenchMetrics.sidebarRowShape,
      minTileHeight: LibraryWorkbenchMetrics.sidebarRowHeight,
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      minLeadingWidth: 24,
      horizontalTitleGap: 12,
      leading: SizedBox(width: 24, child: Icon(icon)),
      title: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: selected ? ameFontWeightSemibold : ameFontWeightRegular,
        ),
      ),
      onTap: onTap,
    );
  }
}
