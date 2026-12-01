import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../domain/library_organization.dart";

IconData libraryAlbumIcon(LibraryAlbumIcon icon) => switch (icon) {
  LibraryAlbumIcon.album => Symbols.photo_album_rounded,
  LibraryAlbumIcon.travel => Symbols.flight_rounded,
  LibraryAlbumIcon.nature => Symbols.forest_rounded,
  LibraryAlbumIcon.pets => Symbols.pets_rounded,
  LibraryAlbumIcon.people => Symbols.group_rounded,
  LibraryAlbumIcon.food => Symbols.restaurant_rounded,
  LibraryAlbumIcon.art => Symbols.palette_rounded,
  LibraryAlbumIcon.work => Symbols.work_rounded,
  LibraryAlbumIcon.study => Symbols.school_rounded,
  LibraryAlbumIcon.games => Symbols.sports_esports_rounded,
  LibraryAlbumIcon.music => Symbols.music_note_rounded,
  LibraryAlbumIcon.memories => Symbols.celebration_rounded,
  LibraryAlbumIcon.camera => Symbols.photo_camera_rounded,
  LibraryAlbumIcon.book => Symbols.menu_book_rounded,
  LibraryAlbumIcon.mood => Symbols.mood_rounded,
  LibraryAlbumIcon.screenshot => Symbols.desktop_windows_rounded,
  LibraryAlbumIcon.code => Symbols.code_rounded,
  LibraryAlbumIcon.chat => Symbols.chat_rounded,
  LibraryAlbumIcon.landscape => Symbols.landscape_rounded,
  LibraryAlbumIcon.beach => Symbols.beach_access_rounded,
  LibraryAlbumIcon.flowers => Symbols.local_florist_rounded,
  LibraryAlbumIcon.city => Symbols.location_city_rounded,
  LibraryAlbumIcon.home => Symbols.home_rounded,
  LibraryAlbumIcon.car => Symbols.directions_car_rounded,
  LibraryAlbumIcon.sports => Symbols.sports_basketball_rounded,
  LibraryAlbumIcon.shopping => Symbols.shopping_bag_rounded,
  LibraryAlbumIcon.documents => Symbols.description_rounded,
  LibraryAlbumIcon.map => Symbols.map_rounded,
  LibraryAlbumIcon.star => Symbols.star_rounded,
  LibraryAlbumIcon.heart => Symbols.favorite_rounded,
};

String libraryAlbumIconLabel(AppLocalizations strings, LibraryAlbumIcon icon) =>
    switch (icon) {
      LibraryAlbumIcon.album => strings.albums,
      LibraryAlbumIcon.travel => strings.albumIconTravel,
      LibraryAlbumIcon.nature => strings.albumIconNature,
      LibraryAlbumIcon.pets => strings.albumIconPets,
      LibraryAlbumIcon.people => strings.albumIconPeople,
      LibraryAlbumIcon.food => strings.albumIconFood,
      LibraryAlbumIcon.art => strings.albumIconArt,
      LibraryAlbumIcon.work => strings.albumIconWork,
      LibraryAlbumIcon.study => strings.albumIconStudy,
      LibraryAlbumIcon.games => strings.albumIconGames,
      LibraryAlbumIcon.music => strings.albumIconMusic,
      LibraryAlbumIcon.memories => strings.albumIconMemories,
      LibraryAlbumIcon.camera => strings.albumIconCamera,
      LibraryAlbumIcon.book => strings.albumIconBook,
      LibraryAlbumIcon.mood => strings.albumIconMood,
      LibraryAlbumIcon.screenshot => strings.albumIconScreenshot,
      LibraryAlbumIcon.code => strings.albumIconCode,
      LibraryAlbumIcon.chat => strings.albumIconChat,
      LibraryAlbumIcon.landscape => strings.albumIconLandscape,
      LibraryAlbumIcon.beach => strings.albumIconBeach,
      LibraryAlbumIcon.flowers => strings.albumIconFlowers,
      LibraryAlbumIcon.city => strings.albumIconCity,
      LibraryAlbumIcon.home => strings.albumIconHome,
      LibraryAlbumIcon.car => strings.albumIconCar,
      LibraryAlbumIcon.sports => strings.albumIconSports,
      LibraryAlbumIcon.shopping => strings.albumIconShopping,
      LibraryAlbumIcon.documents => strings.albumIconDocuments,
      LibraryAlbumIcon.map => strings.albumIconMap,
      LibraryAlbumIcon.star => strings.albumIconStar,
      LibraryAlbumIcon.heart => strings.albumIconHeart,
    };

class LibraryAlbumIconPicker extends StatelessWidget {
  const LibraryAlbumIconPicker({
    required this.value,
    this.onChanged,
    super.key,
  });

  final LibraryAlbumIcon value;
  final ValueChanged<LibraryAlbumIcon>? onChanged;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 368),
    child: Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final icon in LibraryAlbumIcon.values)
          SizedBox.square(
            dimension: 48,
            child: AmeTooltip(
              message: libraryAlbumIconLabel(context.l10n, icon),
              child: IconButton.filledTonal(
                key: ValueKey("album-icon-${icon.name}"),
                isSelected: value == icon,
                onPressed: onChanged == null ? null : () => onChanged!(icon),
                icon: Icon(libraryAlbumIcon(icon)),
              ),
            ),
          ),
      ],
    ),
  );
}
