import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_classification_settings.dart";
import "../../application/library_classification_terms.dart";
import "../../application/library_model_installation.dart";
import "../../domain/library_classification_configuration.dart";
import "../../domain/library_gallery_collection.dart";
import "../library_category_label.dart";
import "../coordination/library_model_setup.dart";
import "library_album_icon.dart";
import "library_classification_icon.dart";
import "library_classification_terms_sheet.dart";
import "library_collection_navigation.dart";
import "library_sidebar_loading_tile.dart";
import "library_sidebar_section_header.dart";
import "library_sidebar_section_toggle.dart";

class LibrarySmartAlbumNavigation extends ConsumerStatefulWidget {
  const LibrarySmartAlbumNavigation({
    required this.collection,
    required this.enabled,
    required this.onSelect,
    super.key,
  });

  final LibraryGalleryCollection collection;
  final bool enabled;
  final ValueChanged<LibraryClassificationCategory> onSelect;

  @override
  ConsumerState<LibrarySmartAlbumNavigation> createState() =>
      _LibrarySmartAlbumNavigationState();
}

class _LibrarySmartAlbumNavigationState
    extends ConsumerState<LibrarySmartAlbumNavigation> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(libraryClassificationNavigationProvider);
    final canInstall = ref.watch(
      libraryModelInstallationProvider.select(
        (installation) => installation?.canStart == true,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LibrarySidebarSectionHeader(
          key: const Key("library-sidebar-smart-heading"),
          title: context.l10n.smartAlbums,
          count: settings.hasValue
              ? settings.value?.visibleCategories.length ?? 0
              : null,
          action: AmeTooltip.iconButton(
            message: context.l10n.editSmartAlbumTerms,
            child: IconButton(
              key: const Key("library-smart-albums-edit"),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(36),
                maximumSize: const Size.square(36),
                iconSize: 18,
                padding: const EdgeInsets.all(8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed:
                  ref.watch(libraryClassificationTermsServiceProvider) == null
                  ? null
                  : () => showLibraryClassificationTerms(context),
              icon: const Icon(Symbols.edit_rounded),
            ),
          ),
          trailing: LibrarySidebarSectionToggle(
            key: const Key("library-sidebar-smart-expand"),
            label: context.l10n.smartAlbums,
            expanded: _expanded,
            onPressed: () => setState(() => _expanded = !_expanded),
          ),
        ),
        AmeDisclosure(
          child: _expanded
              ? Column(
                  children: settings.when(
                    skipLoadingOnReload: true,
                    data: (value) => [
                      if (value == null || value.visibleCategories.isEmpty)
                        LibraryCollectionPlaceholder(
                          tileKey: const Key("library-sidebar-smart-empty"),
                          label: context.l10n.noClassificationResults,
                          icon: Symbols.photo_album_rounded,
                          trailing: value?.installationSelected == false
                              ? AmeTooltip.iconButton(
                                  message: context.l10n.downloadModel,
                                  child: IconButton(
                                    style: IconButton.styleFrom(
                                      fixedSize: const Size.square(36),
                                      iconSize: 20,
                                      padding: const EdgeInsets.all(8),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: canInstall
                                        ? () => showLibraryModelSetup(
                                            context,
                                            ref,
                                          )
                                        : null,
                                    icon: const Icon(Symbols.download_rounded),
                                  ),
                                )
                              : null,
                        ),
                      for (final category
                          in value?.visibleCategories ??
                              const <LibraryClassificationCategory>[])
                        LibraryCollectionTile(
                          tileKey: ValueKey(
                            "library-sidebar-smart-${category.id}",
                          ),
                          icon: libraryAlbumIcon(
                            libraryClassificationIcon(category),
                          ),
                          label: libraryCategoryLabel(context.l10n, category),
                          selected:
                              widget.collection
                                  is LibrarySmartAlbumCollection &&
                              (widget.collection as LibrarySmartAlbumCollection)
                                      .categoryId ==
                                  category.id,
                          onTap: widget.enabled
                              ? () => widget.onSelect(category)
                              : null,
                        ),
                      if (value?.installationSelected == false &&
                          value!.visibleCategories.isNotEmpty)
                        LibraryCollectionTile(
                          selected: false,
                          icon: Symbols.download_rounded,
                          label: context.l10n.downloadModel,
                          onTap: canInstall
                              ? () => showLibraryModelSetup(context, ref)
                              : null,
                        ),
                    ],
                    loading: () => [
                      LibrarySidebarLoadingTile(
                        semanticsLabel: context.l10n.loadingSmartAlbums,
                      ),
                    ],
                    error: (error, stack) => [
                      ListTile(
                        title: Text(context.l10n.categoriesUnavailable),
                        trailing: TextButton(
                          onPressed: () {
                            ref.invalidate(
                              libraryClassificationNavigationProvider,
                            );
                          },
                          child: Text(context.l10n.retry),
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
