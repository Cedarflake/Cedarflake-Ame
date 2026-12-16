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
    final active = widget.collection is LibraryOnThisDayCollection;
    if (!active || scope == widget.collection) {
      _requested = null;
    } else if (widget.enabled && scope != _requested) {
      _requested = scope;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _requested != scope) return;
        if (widget.enabled && scope == ref.read(memoryCollectionProvider)) {
          widget.onSelect(scope);
        } else {
          _requested = null;
        }
      });
    }
    final available = ref.watch(memoryAvailabilityProvider);
    if (!(available.value ?? false)) return const SizedBox.shrink();
    return LibraryCollectionTile(
      key: const Key("library-sidebar-memories"),
      selected: active,
      label: context.l10n.onThisDay,
      icon: Symbols.history_rounded,
      onTap: widget.enabled ? () => widget.onSelect(scope) : null,
    );
  }
}
