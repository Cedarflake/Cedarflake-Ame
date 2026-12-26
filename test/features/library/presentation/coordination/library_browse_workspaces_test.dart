import "dart:async";

import "package:cedarflake_ame/features/library/application/library_browse_admission.dart";
import "package:cedarflake_ame/features/library/application/library_quality_scope.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_query_activity.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_browse_workspaces.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_organization_mode.dart";
import "package:flutter_test/flutter_test.dart";

import "../../support/library_review_fixture.dart";

void main() {
  late ReviewSurfaceFixture surface;
  late LibraryOrganizationMode review;
  late LibraryBrowseWorkspaces navigation;
  late LibraryWorkspace visible;
  late _EntryService service;
  late String localeName;

  setUp(() {
    surface = ReviewSurfaceFixture();
    service = _EntryService();
    review = LibraryOrganizationMode(service, surface);
    visible = LibraryWorkspace.gallery;
    localeName = "zh_Hans";
    navigation = LibraryBrowseWorkspaces(
      surface: surface,
      review: review,
      readLocaleName: () => localeName,
      publish: (workspace) => visible = workspace,
    );
  });
  tearDown(() {
    navigation.dispose();
    review.dispose();
  });

  test(
    "clearing recognition in Settings only retires the affected temporary filter",
    () async {
      const filtered = LibraryMetadataFilter(
        imageText: "spring",
        imageTextCursor: 4,
        cameraText: "camera",
      );
      surface.library = surface.library.copyWith(
        query: const LibraryGalleryQuery(metadataFilter: filtered),
      );
      await navigation.select(LibraryWorkspace.albums);
      surface.library = surface.library.copyWith(
        query: const LibraryGalleryQuery(
          collection: LibraryGalleryCollection.album("a"),
          metadataFilter: filtered,
        ),
      );
      await navigation.select(LibraryWorkspace.settings);
      final current = navigation.forgetIndex(LibraryPhotoIndex.text);
      expect(current.metadataFilter.imageText, isEmpty);
      expect(current.metadataFilter.imageTextCursor, isNull);
      expect(current.metadataFilter.cameraText, "camera");
      expect(current.collection, const LibraryGalleryCollection.album("a"));
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query.metadataFilter.imageText, isEmpty);
      expect(surface.library.query.metadataFilter.cameraText, "camera");
    },
  );

  test(
    "returning to Albums after removing a rule cannot restore the retired entry",
    () async {
      await navigation.select(LibraryWorkspace.albums);
      final rule = LibraryRuleCollection(
        (id: BigInt.one, revision: BigInt.one, name: "Spring"),
        const LibraryAllCollection(),
        null,
      );
      surface.library = surface.library.copyWith(
        query: LibraryGalleryQuery(collection: rule, searchText: "blossom"),
      );
      await navigation.select(LibraryWorkspace.gallery);
      await navigation.select(LibraryWorkspace.albums);
      expect(surface.library.query.collection, rule);
      surface.library = surface.library.copyWith(
        query: const LibraryGalleryQuery(),
      );
      await navigation.select(LibraryWorkspace.gallery);
      await navigation.select(LibraryWorkspace.albums);
      expect(surface.library.query.collection, isA<LibraryAllCollection>());
      expect(surface.library.query.searchText, isEmpty);
    },
  );

  test(
    "checking quality never changes the gallery scope or carries issues into another workspace",
    () async {
      const ordinary = LibraryGalleryQuery(
        rootId: "root",
        folderRelativePath: "Trip",
        duplicateMode: LibraryGalleryDuplicateMode.merged,
        metadataFilter: LibraryMetadataFilter(cameraText: "lens"),
      );
      surface.library = surface.library.copyWith(query: ordinary);
      await navigation.select(LibraryWorkspace.duplicates);
      await navigation.select(LibraryWorkspace.quality);
      expect(visible.railDestination, LibraryWorkspace.duplicates);
      expect(surface.library.query.metadataFilter.quality?.cursor, 0);
      expect(surface.library.query.metadataFilter.cameraText, isEmpty);
      expect(surface.library.query.rootId, isNull);
      expect(
        surface.library.query.duplicateMode,
        LibraryGalleryDuplicateMode.all,
      );
      final sample = LibraryQualityScope.choose(
        surface.library.query,
        LibraryQualityIssue.small,
        91,
      );
      surface.library = surface.library.copyWith(query: sample);
      await navigation.select(LibraryWorkspace.albums);
      expect(surface.library.query.metadataFilter.quality, isNull);
      await navigation.select(LibraryWorkspace.quality);
      expect(
        surface.library.query.metadataFilter.quality?.issue,
        LibraryQualityIssue.small,
      );
      expect(navigation.galleryQuery, ordinary);
      surface.library = surface.library.copyWith(query: sample);
      expect(
        navigation
            .forgetIndex(LibraryPhotoIndex.quality)
            .metadataFilter
            .quality
            ?.cursor,
        0,
      );
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query, ordinary);
      expect(surface.positions.last, isNotNull);
    },
  );

  Future<void> visitAlbum() async {
    await navigation.select(LibraryWorkspace.albums);
    surface.library = surface.library.copyWith(
      query: surface.library.query.copyWith(
        collection: const LibraryGalleryCollection.album("a"),
        rootId: null,
      ),
    );
  }

  for (final waitingOnBoundary in [true, false]) {
    test(
      "navigation publishes before ${waitingOnBoundary ? 'boundary' : 'first queue'} admission finishes",
      () async {
        final boundary = Completer<BigInt>();
        final query = Completer<bool>();
        if (waitingOnBoundary) {
          service.boundary = boundary.future;
        } else {
          surface.publishing = () => query.future;
        }
        final entering = navigation.select(LibraryWorkspace.review);
        await Future<void>.delayed(Duration.zero);
        final switching = navigation.select(LibraryWorkspace.albums);
        expect(visible, LibraryWorkspace.albums);
        final pending = navigation.presentGallery(surface.library);
        expect(LibraryBrowseAdmission(pending).canBrowse, isFalse);
        expect(pending.assets, same(surface.library.assets));
        if (waitingOnBoundary) {
          boundary.complete(BigInt.from(7));
        } else {
          surface.publishing = null;
          query.complete(true);
        }
        await entering;
        await switching;
        expect(visible, LibraryWorkspace.albums);
        expect(review.isActive, isFalse);
        expect(review.busy, isFalse);
        expect(surface.library.query.organizationQueue, isNull);
        for (final collection in [
          const LibraryGalleryCollection.album("a"),
          const LibraryGalleryCollection.favorites(),
        ]) {
          expect(
            await surface.showReviewQuery(
              surface.library.query.copyWith(collection: collection),
            ),
            isTrue,
          );
          expect(surface.library.query.collection, collection);
        }
        await navigation.select(LibraryWorkspace.gallery);
        expect(review.isActive, isFalse);
        await navigation.select(LibraryWorkspace.review);
        expect(review.isActive, isTrue);
        expect(surface.restored!.isSelecting, isTrue);
        expect(surface.positions.last!.globalItemIndex, 23);
      },
    );
  }

  test(
    "a workspace restoration excludes new mode entry until it publishes",
    () async {
      await visitAlbum();
      await navigation.select(LibraryWorkspace.gallery);
      final query = Completer<bool>();
      surface.publishing = () => query.future;
      final switching = navigation.select(LibraryWorkspace.albums);
      expect(visible, LibraryWorkspace.albums);
      expect(review.busy, isTrue);
      final pending = navigation.presentGallery(surface.library);
      expect(
        pending.query.collection,
        const LibraryGalleryCollection.album("a"),
      );
      expect(pending.assets, isEmpty);
      expect(pending.isRefreshingQuery, isTrue);
      expect(surface.library.assets, isNotEmpty);
      await review.enter();
      query.complete(true);
      await switching;
      expect(visible, LibraryWorkspace.albums);
      expect(review.isActive, isFalse);
      expect(
        surface.library.query.collection,
        const LibraryGalleryCollection.album("a"),
      );
    },
  );

  test(
    "failed entry releases navigation without creating a review snapshot",
    () async {
      final boundary = Completer<BigInt>();
      service.boundary = boundary.future;
      final entering = navigation.select(LibraryWorkspace.review);
      await Future<void>.delayed(Duration.zero);
      final switching = navigation.select(LibraryWorkspace.albums);
      boundary.completeError(StateError("boundary unavailable"));
      await entering;
      await switching;
      expect(visible, LibraryWorkspace.albums);
      expect(review.isActive, isFalse);
      await navigation.select(LibraryWorkspace.gallery);
      expect(review.isActive, isFalse);
      expect(surface.restored!.isSelecting, isFalse);
    },
  );

  test(
    "search preparation cannot delay or replace the selected page",
    () async {
      navigation.dispose();
      final preparation = Completer<void>();
      navigation = LibraryBrowseWorkspaces(
        surface: surface,
        review: review,
        readLocaleName: () => localeName,
        publish: (workspace) => visible = workspace,
        prepareNavigation: (_) => preparation.future,
      );
      final first = navigation.select(LibraryWorkspace.albums);
      expect(visible, LibraryWorkspace.albums);
      final last = navigation.select(LibraryWorkspace.duplicates);
      expect(visible, LibraryWorkspace.duplicates);
      preparation.complete();
      await first;
      await last;
      expect(visible, LibraryWorkspace.duplicates);
      expect(surface.queries, isEmpty);
      expect(surface.restored, isNull);
    },
  );

  test(
    "ordinary destination switches retain scope and reset position and selection",
    () async {
      surface.library = surface.library.copyWith(
        query: surface.library.query.copyWith(rootId: "source"),
      );
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.restored, isNull);
      await visitAlbum();
      expect(surface.restored!.isSelecting, isFalse);
      expect(surface.restored!.selection.isEmpty, isTrue);
      expect(surface.queries, isEmpty);
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query.rootId, "source");
      expect(surface.library.query.collection, isA<LibraryAllCollection>());
      expect(surface.restored!.isSelecting, isFalse);
      expect(surface.restored!.selection.isEmpty, isTrue);
      expect(surface.positions.last, isNull);
      await navigation.select(LibraryWorkspace.albums);
      expect(surface.restored!.isSelecting, isFalse);
      expect(surface.restored!.selection.isEmpty, isTrue);
      expect(surface.positions.last, isNull);
      expect(
        surface.library.query.collection,
        const LibraryGalleryCollection.album("a"),
      );
      expect(surface.library.query.rootId, isNull);
      final reads = surface.queries.length;
      await navigation.select(LibraryWorkspace.settings);
      await navigation.select(LibraryWorkspace.albums);
      expect(visible, LibraryWorkspace.albums);
      expect(surface.queries.length, reads + 1);
    },
  );

  for (final locales in [
    ["en"],
    ["en", "ja", "zh_Hans"],
  ]) {
    test("Settings retains browsing across ${locales.join(' → ')}", () async {
      final before = surface.captureBrowse();
      await navigation.select(LibraryWorkspace.settings);
      for (final locale in locales) {
        localeName = locale;
        navigation.observeLocale(locale);
      }
      await navigation.select(LibraryWorkspace.gallery);
      expect(visible, LibraryWorkspace.gallery);
      expect(surface.restored, isNull);
      expect(surface.queries, isEmpty);
      final after = surface.captureBrowse();
      expect(
        after.selection.includedAssetIds,
        before.selection.includedAssetIds,
      );
      expect(after.isSelecting, before.isSelecting);
      expect(after.position!.globalItemIndex, before.position!.globalItemIndex);
      expect(after.position!.itemFraction, before.position!.itemFraction);

      await navigation.select(LibraryWorkspace.settings);
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.restored!.selection.isEmpty, isTrue);
    });
  }

  test(
    "language changes during pending restoration belong to Settings",
    () async {
      await visitAlbum();
      final pending = Completer<bool>();
      surface.publishing = () => pending.future;
      final returning = navigation.select(LibraryWorkspace.gallery);
      final settings = navigation.select(LibraryWorkspace.settings);
      expect(visible, LibraryWorkspace.settings);
      localeName = "en";
      navigation.observeLocale(localeName);
      pending.complete(true);
      await returning;
      await settings;
      surface.publishing = null;
      final reads = surface.queries.length;
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.queries.length, reads);
      expect(visible, LibraryWorkspace.gallery);
    },
  );

  test(
    "returning to Library restores organization mode scope position and selection",
    () async {
      await review.enter();
      expect(review.isActive, isTrue);
      await review.changeQuery(
        surface.library.query.copyWith(rootId: "review-source"),
      );
      final organized = surface.captureBrowse();
      await visitAlbum();
      expect(review.isActive, isFalse);
      await navigation.select(LibraryWorkspace.gallery);
      expect(
        surface.library.query.organizationQueue,
        LibraryOrganizationQueue.pending,
      );
      expect(surface.library.query.rootId, "review-source");
      expect(review.isActive, isTrue);
      expect(surface.restored!.isSelecting, isTrue);
      expect(
        surface.restored!.selection.includedAssetIds,
        organized.selection.includedAssetIds,
      );
      expect(surface.positions.last!.globalItemIndex, 23);
      expect(surface.positions.last!.itemFraction, .3);
      await review.exit();
      await visitAlbum();
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.restored!.isSelecting, isFalse);
      expect(surface.restored!.selection.isEmpty, isTrue);
      expect(surface.positions.last, isNull);
    },
  );

  for (final destination in [
    LibraryWorkspace.duplicates,
    LibraryWorkspace.fileHistory,
    LibraryWorkspace.settings,
  ]) {
    test(
      "ordinary Library resets after visiting ${destination.name}",
      () async {
        surface.library = surface.library.copyWith(
          query: surface.library.query.copyWith(rootId: "source"),
        );
        await navigation.select(destination);
        expect(visible, destination);
        expect(surface.queries, isEmpty);
        await navigation.select(LibraryWorkspace.gallery);
        expect(visible, LibraryWorkspace.gallery);
        expect(surface.library.query.rootId, "source");
        expect(surface.restored!.selection.isEmpty, isTrue);
        expect(surface.restored!.isSelecting, isFalse);
        expect(surface.positions.single, isNull);
      },
    );

    test("organizing Library survives a ${destination.name} visit", () async {
      await review.enter();
      final session = review.session;
      final reads = surface.queries.length;
      await navigation.select(destination);
      expect(visible, destination);
      await navigation.select(LibraryWorkspace.gallery);
      expect(visible, LibraryWorkspace.gallery);
      expect(review.isActive, isTrue);
      expect(identical(review.session, session), isTrue);
      expect(surface.queries.length, reads);
      expect(surface.restored, isNull);
    });
  }

  test(
    "failed organization restoration retains its snapshot for retry",
    () async {
      await review.enter();
      await visitAlbum();
      surface.publishing = () async => false;
      await navigation.select(LibraryWorkspace.gallery);
      expect(visible, LibraryWorkspace.gallery);
      expect(review.isActive, isFalse);
      surface.publishing = null;
      expect(await navigation.retry(surface.queries.last), isTrue);
      expect(visible, LibraryWorkspace.gallery);
      expect(review.isActive, isTrue);
      expect(surface.restored!.isSelecting, isTrue);
      expect(surface.positions.last!.globalItemIndex, 23);
    },
  );

  test("a failed restoration remains at the target and allows retry", () async {
    await visitAlbum();
    surface.publishing = () async => false;
    await navigation.select(LibraryWorkspace.gallery);
    expect(visible, LibraryWorkspace.gallery);
    final failed = navigation.presentGallery(surface.library);
    expect(failed.query.collection, isA<LibraryAllCollection>());
    expect(failed.assets, isEmpty);
    expect(failed.queryActivity, isA<LibraryQueryFailed>());
    surface.publishing = null;
    expect(await navigation.retry(surface.queries.last), isTrue);
    expect(visible, LibraryWorkspace.gallery);
  });

  test(
    "the latest destination wins while a previous restoration finishes",
    () async {
      await visitAlbum();
      final pending = Completer<bool>();
      surface.publishing = () => pending.future;
      final switching = navigation.select(LibraryWorkspace.gallery);
      expect(visible, LibraryWorkspace.gallery);
      final returning = navigation.select(LibraryWorkspace.albums);
      expect(visible, LibraryWorkspace.albums);
      pending.complete(true);
      await switching;
      await returning;
      expect(visible, LibraryWorkspace.albums);
      expect(
        surface.library.query.collection,
        const LibraryGalleryCollection.album("a"),
      );
    },
  );

  for (final withText in [false, true]) {
    test(
      "clearing text during album restoration only replaces affected reads, text=$withText",
      () async {
        await visitAlbum();
        final album = surface.library.query;
        if (withText) {
          surface.library = surface.library.copyWith(
            query: album.copyWith(
              metadataFilter: const LibraryMetadataFilter(
                imageText: "spring",
                imageTextCursor: 4,
              ),
            ),
          );
        }
        await navigation.select(LibraryWorkspace.gallery);
        final gallery = surface.library.query;
        await navigation.select(LibraryWorkspace.settings);
        final pending = Completer<bool>();
        surface.publishing = () => pending.future;
        final before = surface.queries.length;
        final switching = navigation.select(LibraryWorkspace.albums);
        expect(surface.queries.length, before + 1);
        navigation.forgetIndex(LibraryPhotoIndex.text);
        surface.publishing = null;
        pending.complete(true);
        await switching;

        expect(navigation.pendingQuery, isNull);
        expect(surface.library.query, album);
        expect(surface.queries.length - before, withText ? 2 : 1);
        await navigation.select(LibraryWorkspace.gallery);
        expect(surface.library.query, gallery);
      },
    );
  }

  test("a cleared person cannot return through a pending album read", () async {
    await navigation.select(LibraryWorkspace.albums);
    surface.library = surface.library.copyWith(
      query: const LibraryGalleryQuery(
        collection: LibraryPersonCollection(personId: 2, cursor: 9),
      ),
    );
    await navigation.select(LibraryWorkspace.gallery);
    final pending = Completer<bool>();
    surface.publishing = () => pending.future;
    final switching = navigation.select(LibraryWorkspace.albums);
    expect(surface.queries.last.collection, isA<LibraryPersonCollection>());
    navigation.forgetPeople();
    surface.publishing = null;
    pending.complete(true);
    await switching;

    expect(navigation.pendingQuery, isNull);
    expect(surface.library.query.collection, isA<LibraryPeopleCollection>());
  });

  test("retry after an index reset only restores the updated scope", () async {
    await visitAlbum();
    final album = surface.library.query;
    final old = album.copyWith(
      metadataFilter: const LibraryMetadataFilter(
        imageText: "spring",
        imageTextCursor: 4,
      ),
    );
    surface.library = surface.library.copyWith(query: old);
    await navigation.select(LibraryWorkspace.gallery);
    final pending = Completer<bool>();
    surface.publishing = () => pending.future;
    final switching = navigation.select(LibraryWorkspace.albums);
    expect(surface.queries.last, old);
    navigation.forgetIndex(LibraryPhotoIndex.text);
    pending.complete(false);
    await switching;

    expect(surface.queries.last, album);
    expect(navigation.pendingQuery, album);
    expect(await navigation.retry(old), isFalse);
    surface.publishing = null;
    expect(await navigation.retry(album), isTrue);
    expect(navigation.pendingQuery, isNull);
    expect(surface.library.query, album);
  });

  void wrapAlbum() {
    surface.library = surface.library.copyWith(
      query: surface.library.query.copyWith(
        collection: LibraryRuleCollection(
          (id: BigInt.one, revision: BigInt.one, name: "Spring"),
          surface.library.query.collection,
          null,
        ),
        searchText: "blossom",
      ),
    );
  }

  test(
    "leaving a rule whose source was removed also drops its filters",
    () async {
      await visitAlbum();
      wrapAlbum();
      final active = surface.library.query;
      await navigation.retireAlbum("other");
      expect(surface.library.query, active);
      expect(await navigation.retireAlbum("a"), isTrue);
      expect(surface.library.query.collection, isA<LibraryAllCollection>());
      expect(surface.library.query.searchText, isEmpty);
    },
  );

  test(
    "a failed restoration stops offering a retired rule for retry",
    () async {
      await visitAlbum();
      wrapAlbum();
      final retired = surface.library.query;
      await navigation.select(LibraryWorkspace.gallery);
      surface.publishing = () async => false;
      await navigation.select(LibraryWorkspace.albums);
      expect(navigation.pendingQuery, retired);
      surface.publishing = null;
      await navigation.retireAlbum("a");
      expect(await navigation.retry(retired), isFalse);
      expect(navigation.pendingQuery, isNull);
      expect(surface.library.query.collection, isA<LibraryAllCollection>());
    },
  );

  for (final wrapped in [false, true]) {
    test(
      "retiring an album invalidates saved and in-flight restoration, rule=$wrapped",
      () async {
        await visitAlbum();
        if (wrapped) wrapAlbum();
        await navigation.select(LibraryWorkspace.gallery);
        final pending = Completer<bool>();
        surface.publishing = () => pending.future;
        final switching = navigation.select(LibraryWorkspace.albums);
        await navigation.retireAlbum("a");
        pending.complete(true);
        await switching;
        expect(visible, LibraryWorkspace.albums);
        expect(surface.library.query.collection, isA<LibraryAllCollection>());
        expect(navigation.pendingQuery, isNull);
        await navigation.select(LibraryWorkspace.albums);
        expect(surface.library.query.collection, isA<LibraryAllCollection>());
      },
    );
  }

  test("disposal retires pending destination publication", () async {
    await visitAlbum();
    final pending = Completer<bool>();
    surface.publishing = () => pending.future;
    final switching = navigation.select(LibraryWorkspace.gallery);
    navigation.dispose();
    pending.complete(true);
    await switching;
    expect(visible, LibraryWorkspace.gallery);
  });
}

class _EntryService extends ReviewServiceFixture {
  Future<BigInt>? boundary;

  @override
  Future<BigInt> admissionBoundary() => boundary ?? super.admissionBoundary();
}
