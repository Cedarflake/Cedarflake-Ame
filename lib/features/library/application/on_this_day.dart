import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../settings/application/ame_preferences.dart";
import "../domain/library_models.dart";
import "library_controller.dart";
import "library_platform_actions.dart";

final localGalleryDateProvider = Provider.autoDispose<String>((ref) {
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return now.toIso8601String().substring(0, 10);
});

final memoryCollectionProvider =
    Provider.autoDispose<LibraryOnThisDayCollection>((ref) {
      final preferences = ref.watch(
        amePreferencesControllerProvider.select((value) => value.memories),
      );
      return LibraryOnThisDayCollection(
        today: ref.watch(localGalleryDateProvider),
        skipScreenshots: preferences.skipScreenshots,
        excludedRoots: preferences.excludedRoots,
        hiddenAssets: preferences.hiddenAssets,
      );
    });

typedef MemoryFolderChoice = ({
  String id,
  String path,
  Future<void> Function()? reveal,
});

final memoryFolderChoicesProvider =
    Provider.autoDispose<List<MemoryFolderChoice>>((ref) {
      final roots = ref.watch(
        libraryControllerProvider.select((state) => state.roots),
      );
      return [
        for (final root in roots)
          (
            id: root.id,
            path: root.displayPath,
            reveal: switch (root.availability) {
              LibraryRootAvailability.available ||
              LibraryRootAvailability.unknown =>
                () => ref
                    .read(libraryPlatformActionsProvider)
                    .revealDirectory(root.path),
              _ => null,
            },
          ),
      ];
    });
