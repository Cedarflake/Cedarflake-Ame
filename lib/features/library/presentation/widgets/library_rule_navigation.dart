import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_rule_albums.dart";
import "../../domain/library_models.dart";
import "../../domain/library_rule_albums.dart";
import "../coordination/library_search.dart";
import "library_collection_navigation.dart";
import "library_rule_editor.dart";
import "library_sidebar_loading_tile.dart";
import "library_sidebar_section_header.dart";
import "library_sidebar_section_toggle.dart";

class LibraryRuleNavigation extends ConsumerStatefulWidget {
  const LibraryRuleNavigation({
    required this.search,
    required this.collection,
    required this.enabled,
    super.key,
  });
  final LibrarySearch search;
  final LibraryGalleryCollection collection;
  final bool enabled;
  @override
  ConsumerState<LibraryRuleNavigation> createState() => _Navigation();
}

class _Navigation extends ConsumerState<LibraryRuleNavigation> {
  // The store reads a bounded page with room for a look-ahead row.
  static const _size = 24;
  final _pages = <BigInt>[];
  bool _expanded = true;

  bool _selected(LibraryRuleAlbum item) => switch (widget.collection) {
    LibraryRuleCollection(:final album) => item.id == album.id,
    _ => false,
  };

  Future<void> _open(LibraryRuleAlbum item) async {
    final store = ref.read(libraryRuleStoreProvider);
    if (store == null || !widget.enabled) return;
    try {
      await widget.search.openRule(
        () async => (await store.resolve(item)).open(item),
      );
    } on Object catch (error) {
      if (!mounted) return;
      final label = switch (error) {
        LibraryRuleFailure(code: "rule_requires_content") =>
          AmeLabel.ruleNoSearch,
        LibraryRuleFailure(code: "rule_album_changed") => AmeLabel.ruleChanged,
        _ => AmeLabel.ruleReadFailed,
      };
      ref.invalidate(libraryRulePageProvider);
      ref
          .read(ameNotificationControllerProvider.notifier)
          .publish(
            AmeNotificationDraft(
              title: label,
              message: const AmeRawMessage(""),
              severity: AmeNotificationSeverity.error,
            ),
          );
    }
  }

  Future<void> _edit(LibraryRuleAlbum item, LibraryRuleEdit action) async {
    if (!widget.enabled) return;
    final result = await showLibraryRuleEditor(
      context,
      action: action,
      previous: item,
    );
    if (!mounted || result == null) return;
    if (action == LibraryRuleEdit.remove) {
      if (_pages.isNotEmpty) setState(_pages.clear);
      if (_selected(item)) {
        await widget.search.openRule(() async => const LibraryGalleryQuery());
      }
    } else if (_selected(item)) {
      await _open(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final provider = libraryRulePageProvider(_pages.lastOrNull);
    final page = ref.watch(provider);
    final entries = page.value ?? const <LibraryRuleAlbum>[];
    final firstPageReady = _pages.isEmpty && page.hasValue && !page.hasError;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LibrarySidebarSectionHeader(
          title: strings.ruleAlbums,
          count: firstPageReady && entries.length <= _size
              ? entries.length
              : null,
          trailing: LibrarySidebarSectionToggle(
            label: strings.ruleAlbums,
            expanded: _expanded,
            onPressed: () => setState(() => _expanded = !_expanded),
          ),
        ),
        AmeDisclosure(
          child: !_expanded
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (page.isLoading && !page.hasValue && !page.hasError)
                      LibrarySidebarLoadingTile(
                        semanticsLabel: strings.loadingRuleAlbums,
                      ),
                    if (page.hasError)
                      ListTile(
                        title: Text(strings.ruleReadFailed),
                        trailing: TextButton(
                          onPressed: () => ref.invalidate(provider),
                          child: Text(strings.retry),
                        ),
                      ),
                    if (firstPageReady && entries.isEmpty)
                      LibraryCollectionPlaceholder(
                        tileKey: const Key("library-sidebar-rule-empty"),
                        label: strings.ruleAlbumsEmpty,
                        icon: Symbols.bookmark_rounded,
                      ),
                    for (final item in entries.take(_size))
                      LibraryCollectionTile(
                        tileKey: ValueKey("library-rule-${item.id}"),
                        selected: _selected(item),
                        label: item.name,
                        icon: Symbols.bookmark_rounded,
                        onTap: widget.enabled ? () => _open(item) : null,
                        trailing: AmePopupMenuButton<LibraryRuleEdit>(
                          labels: [strings.rename, strings.deleteAlbum],
                          items: [
                            PopupMenuItem(
                              value: LibraryRuleEdit.rename,
                              child: AmeMenuItemContent(
                                icon: Symbols.edit_rounded,
                                label: strings.rename,
                              ),
                            ),
                            PopupMenuItem(
                              value: LibraryRuleEdit.remove,
                              child: AmeMenuItemContent(
                                icon: Symbols.delete_rounded,
                                label: strings.deleteAlbum,
                              ),
                            ),
                          ],
                          onSelected: (action) => _edit(item, action),
                          builder: (context, openMenu) => AmeTooltip.iconButton(
                            message: strings.more,
                            child: IconButton(
                              icon: const Icon(Symbols.more_vert_rounded),
                              onPressed: widget.enabled ? openMenu : null,
                            ),
                          ),
                        ),
                      ),
                    if (_pages.isNotEmpty || entries.length > _size)
                      Row(
                        children: [
                          TextButton(
                            onPressed: page.isLoading || _pages.isEmpty
                                ? null
                                : () => setState(_pages.removeLast),
                            child: Text(strings.previousPage),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: page.isLoading || entries.length <= _size
                                ? null
                                : () => setState(
                                    () => _pages.add(entries[_size - 1].id),
                                  ),
                            child: Text(strings.nextPage),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
