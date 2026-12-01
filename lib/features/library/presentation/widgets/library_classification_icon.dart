import "../../domain/library_classification_configuration.dart";
import "../../domain/library_organization.dart";

LibraryAlbumIcon libraryClassificationIcon(
  LibraryClassificationCategory category,
) => category.icon ?? libraryClassificationDefaultIcon(category.id);

LibraryAlbumIcon libraryClassificationDefaultIcon(String id) => switch (id) {
  "photo" => LibraryAlbumIcon.camera,
  "illustration" => LibraryAlbumIcon.art,
  "comic" => LibraryAlbumIcon.book,
  "meme" => LibraryAlbumIcon.mood,
  "screenshot" => LibraryAlbumIcon.screenshot,
  _ => LibraryAlbumIcon.album,
};
