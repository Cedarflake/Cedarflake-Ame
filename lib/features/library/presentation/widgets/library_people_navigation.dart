import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_people.dart";
import "../../domain/library_gallery_collection.dart";
import "library_collection_navigation.dart";
import "library_people_dialog.dart";

class LibraryPeopleNavigation extends ConsumerWidget {
  const LibraryPeopleNavigation({
    required this.collection,
    required this.enabled,
    required this.onSelect,
    super.key,
  });

  final LibraryGalleryCollection collection;
  final bool enabled;
  final ValueChanged<LibraryPersonCollection> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(libraryPeopleProvider);
    return LibraryCollectionTile(
      tileKey: const Key("library-sidebar-people"),
      selected: collection is LibraryPersonCollection,
      label: context.l10n.peopleTitle,
      icon: Symbols.people_rounded,
      onTap: enabled && people != null
          ? () async {
              final choice = await showLibraryPeople(
                context,
                people,
                browse: true,
              );
              if (!context.mounted || choice == null) return;
              onSelect(choice);
            }
          : null,
    );
  }
}
