import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/on_this_day.dart";
import "../../domain/library_gallery_collection.dart";
import "library_collection_navigation.dart";

class LibraryMemoryNavigation extends ConsumerStatefulWidget {
  const LibraryMemoryNavigation({
    required this.collection,
    required this.enabled,
    required this.onSelect,
    super.key,
  });

  final LibraryGalleryCollection collection;
  final bool enabled;
  final ValueChanged<LibraryOnThisDayCollection> onSelect;

  @override
  ConsumerState<LibraryMemoryNavigation> createState() =>
      _LibraryMemoryNavigationState();
}

class _LibraryMemoryNavigationState
    extends ConsumerState<LibraryMemoryNavigation> {
  LibraryOnThisDayCollection? _requested;

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(memoryCollectionProvider);
    final current = widget.collection;
    final active = current is LibraryOnThisDayCollection;
    final updated = active && current.today == scope.today
        ? scope.forYear(current.year)
        : scope;
    if (!active || updated == current) {
      _requested = null;
    } else if (widget.enabled && updated != _requested) {
      _requested = updated;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _requested != updated || widget.collection != current) {
          return;
        }
        if (widget.enabled && scope == ref.read(memoryCollectionProvider)) {
          widget.onSelect(updated);
        } else {
          _requested = null;
        }
      });
    }
    return LibraryCollectionTile(
      key: const Key("library-sidebar-memories"),
      selected: active,
      label: context.l10n.onThisDay,
      icon: Symbols.history_rounded,
      onTap: widget.enabled ? () => widget.onSelect(scope) : null,
    );
  }
}
