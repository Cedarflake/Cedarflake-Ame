import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../settings/application/ame_preferences.dart";
import "../domain/library_models.dart";
import "library_catalog.dart";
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

final memoryAvailabilityProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final collection = ref.watch(memoryCollectionProvider);
  final configured = ref.watch(
    libraryControllerProvider.select((state) => state.roots.isNotEmpty),
  );
  if (!configured) return false;
  final catalog = ref.watch(libraryCatalogProvider);
  // Publish a completed probe even while background imports are making progress.
  var loading = true;
  var changed = false;
  Timer? timer;
  void refresh() {
    if (!ref.mounted || loading || !changed) return;
    timer ??= Timer(const Duration(seconds: 2), ref.invalidateSelf);
  }

  ref.onDispose(() => timer?.cancel());
  ref.listen(
    libraryControllerProvider.select((state) => state.catalogRevision),
    (previous, next) {
      changed = true;
      refresh();
    },
  );
  try {
    final page = await catalog.load(
      maxItems: 1,
      query: LibraryGalleryQuery(collection: collection),
    );
    return page.assets.isNotEmpty;
  } finally {
    loading = false;
    refresh();
  }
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
