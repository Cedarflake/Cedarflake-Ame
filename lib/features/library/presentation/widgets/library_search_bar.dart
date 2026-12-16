import "dart:async";
import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_menu_choice.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../domain/library_view_preferences.dart";
import "../coordination/library_search.dart";
import "library_photo_text_dialog.dart";

class LibrarySearchBar extends StatelessWidget {
  const LibrarySearchBar({
    required this.controller,
    required this.enabled,
    this.onChanged,
    this.discovery,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final LibrarySearch? discovery;

  @override
  Widget build(BuildContext context) {
    final search = discovery;
    final semantic = search?.mode == LibrarySearchMode.content;
    final hint = switch (search?.referenceName) {
      final String name => context.l10n.photosRelatedTo(name),
      null =>
        semantic ? context.l10n.contentSearchHint : context.l10n.fileSearchHint,
    };
    return SearchBar(
      key: const Key("library-search"),
      constraints: const BoxConstraints(minHeight: 44, maxHeight: 44),
      controller: controller,
      enabled: enabled,
      hintText: hint,
      padding: const WidgetStatePropertyAll(
        EdgeInsetsDirectional.only(start: 8, end: 4),
      ),
      leading: const SizedBox.square(
        dimension: 40,
        child: Center(child: Icon(Symbols.search_rounded, size: 24)),
      ),
      trailing: [
        SizedBox.square(
          dimension: 40,
          child:
              search != null &&
                  !search.loading &&
                  (search.hasUpdates || search.error != null)
              ? AmeTooltip(
                  message: search.error != null
                      ? context.l10n.retrySearch
                      : context.l10n.updateSearchResults,
                  child: IconButton(
                    onPressed: enabled ? search.retry : null,
                    icon: const Icon(Symbols.refresh_rounded),
                  ),
                )
              : Center(
                  child: SizedBox.square(
                    dimension: 18,
                    child: AmeCircularProgress(
                      active: search?.loading ?? false,
                      strokeWidth: 2,
                    ),
                  ),
                ),
        ),
        if (controller.text.isNotEmpty || (search?.related ?? false))
          AmeTooltip(
            message: context.l10n.clearSearch,
            child: IconButton(
              onPressed: enabled
                  ? () {
                      if (search != null) {
                        search.clear();
                      } else {
                        controller.clear();
                        onChanged?.call("");
                      }
                    }
                  : null,
              icon: const Icon(Symbols.close_rounded),
            ),
          ),
        if (search != null) _SearchMenu(search: search, enabled: enabled),
      ],
      onChanged: onChanged,
      onSubmitted: search == null ? onChanged : (_) => search.submit(),
    );
  }
}

enum _SearchChoice { content, fileName, imageText, currentScope, entireLibrary }

class _SearchMenu extends StatelessWidget {
  const _SearchMenu({required this.search, required this.enabled});
  final LibrarySearch search;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final label = search.mode == LibrarySearchMode.content
        ? context.l10n.searchContent
        : context.l10n.searchNamePath;
    return AmePopupMenuButton<_SearchChoice>(
      labels: [
        context.l10n.searchContent,
        context.l10n.searchNamePath,
        context.l10n.photoTextTitle,
        context.l10n.searchCurrentScope,
        context.l10n.searchEntireLibrary,
      ],
      leadingIconWidth: AmeMenuMetrics.selectionIndicatorSlotWidth,
      items: [
        if (search.available)
          ameMenuChoice(
            value: _SearchChoice.content,
            label: context.l10n.searchContent,
            icon: Symbols.image_rounded,
            isSelected: search.mode == LibrarySearchMode.content,
          ),
        ameMenuChoice(
          value: _SearchChoice.fileName,
          label: context.l10n.searchNamePath,
          icon: Symbols.text_fields_rounded,
          isSelected: search.mode == LibrarySearchMode.fileName,
        ),
        ameMenuChoice(
          key: const Key("search-image-text"),
          value: _SearchChoice.imageText,
          label: context.l10n.photoTextTitle,
          icon: Symbols.text_snippet_rounded,
          isToggle: true,
          isSelected: search.readQuery().metadataFilter.imageText.isNotEmpty,
        ),
        const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        ameMenuChoice(
          value: _SearchChoice.currentScope,
          label: context.l10n.searchCurrentScope,
          icon: Symbols.folder_open_rounded,
          isSelected: !search.wholeLibrary,
        ),
        ameMenuChoice(
          value: _SearchChoice.entireLibrary,
          label: context.l10n.searchEntireLibrary,
          icon: Symbols.photo_library_rounded,
          isSelected: search.wholeLibrary,
        ),
      ],
      onSelected: (choice) {
        switch (choice) {
          case _SearchChoice.content:
            search.selectMode(LibrarySearchMode.content);
          case _SearchChoice.fileName:
            search.selectMode(LibrarySearchMode.fileName);
          case _SearchChoice.imageText:
            unawaited(showLibraryPhotoText(context, search: search));
          case _SearchChoice.currentScope:
            search.selectScope(false);
          case _SearchChoice.entireLibrary:
            search.selectScope(true);
        }
      },
      builder: (context, openMenu) => AmeTooltip(
        message:
            "$label · ${search.wholeLibrary ? context.l10n.searchEntireLibrary : context.l10n.searchCurrentScope}",
        child: SizedBox.square(
          dimension: 40,
          child: IconButton(
            key: const Key("library-search-menu"),
            onPressed: enabled ? openMenu : null,
            icon: const Icon(Symbols.arrow_drop_down_rounded, size: 24),
          ),
        ),
      ),
    );
  }
}
