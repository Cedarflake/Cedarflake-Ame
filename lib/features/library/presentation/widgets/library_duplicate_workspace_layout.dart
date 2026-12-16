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
import "library_main_surface.dart";
import "library_organize_tools.dart";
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
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final surfaces = AmeWorkbenchSurfaces.of(context);
      final content = Expanded(
        child: Padding(
          padding: const EdgeInsets.only(
            left: LibraryWorkbenchMetrics.contentInset,
          ),
          child: LibraryMainSurface(child: child),
        ),
      );
      if (constraints.maxWidth < 840) {
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: NavigationBar(
                    backgroundColor: surfaces.chrome,
                    indicatorColor: surfaces.selection,
                    selectedIndex: _destinations(
                      context.l10n,
                    ).indexWhere((item) => item.$1 == view),
                    onDestinationSelected: (index) =>
                        onViewChanged(_destinations(context.l10n)[index].$1),
                    destinations: [
                      for (final (value, label, icon) in _destinations(
                        context.l10n,
                      ))
                        NavigationDestination(
                          key: ValueKey("duplicate-view-${value.name}"),
                          icon: Icon(
                            icon,
                            color: value == view ? surfaces.onSelection : null,
                          ),
                          label: label,
                        ),
                    ],
                  ),
                ),
                if (tools case final actions?) actions.menu(context),
              ],
            ),
            content,
          ],
        );
      }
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
        sidebar: Material(
          type: MaterialType.transparency,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            children: [
              for (final (value, label, icon) in _destinations(context.l10n))
                ListTile(
                  key: ValueKey("duplicate-view-${value.name}"),
                  contentPadding: const EdgeInsets.only(left: 16, right: 4),
                  minLeadingWidth: 24,
                  horizontalTitleGap: 12,
                  leading: SizedBox(width: 24, child: Icon(icon, size: 24)),
                  title: Text(
                    label,
                    style: TextStyle(
                      fontWeight: view == value
                          ? ameFontWeightSemibold
                          : ameFontWeightRegular,
                    ),
                  ),
                  selected: view == value,
                  selectedTileColor: surfaces.selection,
                  selectedColor: surfaces.onSelection,
                  shape: LibraryWorkbenchMetrics.sidebarRowShape,
                  minTileHeight: LibraryWorkbenchMetrics.sidebarRowHeight,
                  onTap: () => onViewChanged(value),
                ),
              if (tools case final actions?) ...actions.sidebar(context),
            ],
          ),
        ),
      );
    },
  );
}
