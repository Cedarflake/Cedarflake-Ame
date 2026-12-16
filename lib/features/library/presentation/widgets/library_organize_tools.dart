import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_workbench_controller.dart";
import "../../domain/library_models.dart";
import "../coordination/library_browse_workspaces.dart";
import "library_file_history.dart";
import "library_quality_dialog.dart";
import "library_sidebar_section_header.dart";
import "library_workbench_metrics.dart";

typedef _Tool = ({String id, IconData icon, String label, VoidCallback? run});

class LibraryOrganizeTools {
  const LibraryOrganizeTools({
    required this.navigation,
    required this.canBrowse,
    required this.quality,
    required this.onFilter,
  });

  final LibraryBrowseWorkspaces navigation;
  final bool canBrowse;
  final LibraryPhotoIndexController? quality;
  final ValueChanged<LibraryGalleryQuery> onFilter;

  Future<void> _quality(
    BuildContext context,
    LibraryPhotoIndexController index,
  ) async {
    final opening = navigation.galleryQuery;
    final filter = await showLibraryQuality(
      context,
      index,
      filter: opening.metadataFilter,
    );
    if (!context.mounted ||
        filter == null ||
        navigation.selected != LibraryWorkspace.duplicates ||
        opening != navigation.galleryQuery) {
      return;
    }
    await navigation.select(LibraryWorkspace.gallery);
    if (!context.mounted ||
        navigation.selected != LibraryWorkspace.gallery ||
        navigation.pendingQuery != null ||
        navigation.galleryQuery != opening) {
      return;
    }
    if (filter != opening.metadataFilter) {
      onFilter(opening.copyWith(metadataFilter: filter));
    }
  }

  List<_Tool> _items(BuildContext context) {
    final strings = context.l10n;
    return [
      if (quality case final index?)
        (
          id: "quality",
          label: strings.qualityTitle,
          icon: Symbols.center_focus_strong_rounded,
          run: canBrowse ? () => unawaited(_quality(context, index)) : null,
        ),
      (
        id: "review",
        label: strings.organizationMode,
        icon: Symbols.checklist_rounded,
        run: canBrowse
            ? () => unawaited(navigation.select(LibraryWorkspace.review))
            : null,
      ),
      (
        id: "history",
        label: strings.fileOperationHistory,
        icon: Symbols.history_rounded,
        run: () => unawaited(showLibraryFileHistory(context)),
      ),
    ];
  }

  List<Widget> sidebar(BuildContext context) => [
    LibrarySidebarSectionHeader(title: context.l10n.organizeTools),
    for (final item in _items(context))
      ListTile(
        key: ValueKey("organize-${item.id}"),
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        minLeadingWidth: 24,
        horizontalTitleGap: 12,
        leading: Icon(item.icon, size: 24),
        title: Text(item.label),
        shape: LibraryWorkbenchMetrics.sidebarRowShape,
        minTileHeight: LibraryWorkbenchMetrics.sidebarRowHeight,
        enabled: item.run != null,
        onTap: item.run,
      ),
  ];

  Widget menu(BuildContext context) {
    final items = _items(context);
    return AmePopupMenuButton<String>(
      labels: items.map((item) => item.label),
      items: [
        for (final item in items)
          PopupMenuItem(
            key: ValueKey("organize-${item.id}"),
            value: item.id,
            enabled: item.run != null,
            child: AmeMenuItemContent(icon: item.icon, label: item.label),
          ),
      ],
      onSelected: (id) => items.firstWhere((item) => item.id == id).run?.call(),
      builder: (_, open) => AmeTooltip(
        message: context.l10n.organizeTools,
        child: IconButton(
          key: const Key("organize-menu"),
          onPressed: open,
          icon: const Icon(Symbols.more_vert_rounded),
        ),
      ),
    );
  }
}
