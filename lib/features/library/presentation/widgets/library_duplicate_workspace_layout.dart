import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../../settings/application/ame_preferences.dart";
import "../../../settings/domain/ame_preferences.dart";
import "../../application/library_workbench_controller.dart";
import "../coordination/library_duplicate_workspace.dart";
import "../coordination/library_organize_tools.dart";
import "library_sidebar_section_header.dart";
import "library_sidebar_transition.dart";
import "library_workbench_metrics.dart";

class LibraryDuplicateWorkspaceLayout extends ConsumerWidget {
  const LibraryDuplicateWorkspaceLayout({
    required this.view,
    required this.onViewChanged,
    required this.child,
    this.tools,
    super.key,
  });

  final LibraryDuplicateView view;
  final ValueChanged<LibraryDuplicateView> onViewChanged;
  final Widget child;
  final LibraryOrganizeTools? tools;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(amePreferencesControllerProvider);
    return LibrarySidebarTransition(
      workspace: LibraryWorkspace.duplicates,
      expanded:
          preferences.sidebarExpanded ??
          MediaQuery.sizeOf(context).width >= 940,
      sidebarWidth: preferences.sidebarWidth.clamp(
        ameMinimumSidebarWidth,
        ameMaximumSidebarWidth,
      ),
      gallery: child,
      sidebar: LibraryOrganizeSidebar(
        view: view,
        onViewChanged: onViewChanged,
        tools: tools,
      ),
    );
  }
}

class LibraryOrganizeSidebar extends StatelessWidget {
  const LibraryOrganizeSidebar({
    required this.view,
    required this.onViewChanged,
    required this.tools,
    super.key,
  });

  final LibraryDuplicateView? view;
  final ValueChanged<LibraryDuplicateView> onViewChanged;
  final LibraryOrganizeTools? tools;

  static List<(LibraryDuplicateView, String, IconData)> _destinations(
    AppLocalizations strings,
  ) => [
    (
      LibraryDuplicateView.exact,
      strings.duplicatePhotos,
      Symbols.file_copy_rounded,
    ),
    (
      LibraryDuplicateView.similar,
      strings.similarPhotos,
      Symbols.layers_rounded,
    ),
    (
      LibraryDuplicateView.ignored,
      strings.ignored,
      Symbols.visibility_off_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final surfaces = AmeWorkbenchSurfaces.of(context);
    Widget entry(
      String key,
      String label,
      IconData icon,
      bool selected,
      VoidCallback? onTap,
    ) => ListTile(
      key: ValueKey(key),
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      minLeadingWidth: 24,
      horizontalTitleGap: 12,
      leading: Icon(icon, size: 24),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? ameFontWeightSemibold : ameFontWeightRegular,
        ),
      ),
      selected: selected,
      selectedTileColor: surfaces.selection,
      selectedColor: surfaces.onSelection,
      shape: LibraryWorkbenchMetrics.sidebarRowShape,
      minTileHeight: LibraryWorkbenchMetrics.sidebarRowHeight,
      enabled: onTap != null || selected,
      onTap: onTap,
    );
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          LibrarySidebarSectionHeader(title: strings.duplicateCleanup),
          for (final (value, label, icon) in _destinations(strings))
            entry(
              "duplicate-view-${value.name}",
              label,
              icon,
              view == value,
              () => onViewChanged(value),
            ),
          if (tools case final actions?) ...[
            LibrarySidebarSectionHeader(title: strings.organizeTools),
            for (final item in actions.actions(context))
              entry(
                "organize-${item.key}",
                item.label,
                item.icon,
                view == null && item.selected,
                item.run,
              ),
          ],
        ],
      ),
    );
  }
}
