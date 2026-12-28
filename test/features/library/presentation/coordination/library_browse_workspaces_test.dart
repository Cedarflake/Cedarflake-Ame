import "dart:async";

import "package:cedarflake_ame/features/library/application/library_browse_admission.dart";
import "package:cedarflake_ame/features/library/application/library_quality_scope.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/library/domain/library_query_activity.dart";
import "package:cedarflake_ame/features/library/domain/library_review.dart";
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
          await switching;
          expect(surface.queries, isEmpty);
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
        expect(surface.restored!.isSelecting, isFalse);
        // Only a queue that actually became active owns a return position.
        await navigation.select(LibraryWorkspace.gallery);
        await navigation.select(LibraryWorkspace.review);
        expect(surface.restored!.isSelecting, isTrue);
        expect(surface.positions.last!.globalItemIndex, 23);
      },
    );
  }

  for (final replacesLoading in [false, true]) {
    test(
      "a reversal cancels only its own workspace read, replaced=$replacesLoading",
      () async {
        navigation.dispose();
        final read = Completer<bool>();
        var cancelled = false;
        navigation = LibraryBrowseWorkspaces(
          surface: surface,
          review: review,
          readLocaleName: () => localeName,
          publish: (workspace) => visible = workspace,
          cancelPendingRead: () {
            cancelled = true;
            read.complete(false);
          },
        );
        void startRead() {
          surface.library = surface.library.copyWith(
            queryActivity: LibraryQueryLoading(surface.queries.last),
          );
        }

        surface.publishing = () {
          startRead();
          return read.future;
        };
        final checking = navigation.select(LibraryWorkspace.quality);
        if (replacesLoading) startRead();
        final leaving = navigation.select(LibraryWorkspace.duplicates);
        expect(cancelled, !replacesLoading);
        if (replacesLoading) read.completeError(StateError("old quality read"));
        await checking;
        await leaving;
        expect(visible, LibraryWorkspace.duplicates);
        expect(navigation.pendingQuery, isNull);
        expect(surface.restored, isNull);
      },
    );
  }

  for (final failsAtBoundary in [false, true]) {
    test(
      "first review failure retries the complete entry, boundary=$failsAtBoundary",
      () async {
        const ordinary = LibraryGalleryQuery(
          rootId: "library-source",
          folderRelativePath: "Trip",
          includeDescendants: false,
        );
        surface.library = surface.library.copyWith(query: ordinary);
        if (failsAtBoundary) {
          service.boundary = Future.error(StateError("boundary unavailable"));
        } else {
          surface.publishing = () async => false;
        }
        await navigation.select(LibraryWorkspace.review);
        expect(visible, LibraryWorkspace.review);
        expect(review.isActive, isFalse);
        expect(review.busy, isFalse);
        final failed = navigation.presentGallery(surface.library);
        expect(failed.assets, isEmpty);
        expect(failed.catalogRevision, isNull);
        final failure = failed.queryActivity as LibraryQueryFailed;
        expect(
          failure.requestedQuery.organizationQueue,
          LibraryOrganizationQueue.pending,
        );
        expect(await navigation.retry(ordinary), isFalse);
        service.boundary = Future.value(BigInt.from(43));
        surface.publishing = null;
        expect(await navigation.retry(failure.requestedQuery), isTrue);
        expect(navigation.pendingQuery, isNull);
        expect(review.isActive, isTrue);
        expect(navigation.galleryQuery, ordinary);
        expect(
          review.session!.query,
          ordinary.copyWith(
            organizationQueue: LibraryOrganizationQueue.pending,
            newSinceAdmission: BigInt.from(43),
          ),
        );
        expect(surface.library.query, review.session!.query);
        expect(await navigation.retry(failure.requestedQuery), isFalse);
        expect(service.starts, isEmpty);
      },
    );
  }

  test(
    "review and quality restore directly without borrowing each other's scope",
    () async {
      const ordinary = LibraryGalleryQuery(
        rootId: "gallery",
        searchText: "winter",
      );
      surface.library = surface.library.copyWith(query: ordinary);
      service.arrivalBoundary = BigInt.from(12);
      await navigation.select(LibraryWorkspace.review);
      await review.changeQuery(
        surface.library.query.copyWith(
          rootId: "review",
          searchText: "spring",
          organizationQueue: LibraryOrganizationQueue.deferred,
        ),
      );
      final queue = surface.library.query;
      final current = review.session!;
      review.open(surface.library.assets.single);
      final entry = current.current!;
      final before = surface.queries.length;
      await navigation.select(LibraryWorkspace.quality);
      expect(current.owns(entry), isFalse);
      expect(review.isActive, isFalse);
      expect(surface.library.query.metadataFilter.quality, isNotNull);
      expect(surface.library.query.organizationQueue, isNull);
      expect(surface.library.query.searchText, isEmpty);
      expect(surface.queries.skip(before), [surface.library.query]);
      expect(navigation.galleryQuery, ordinary);
      service.arrivalBoundary = BigInt.from(28);
      navigation.updateScopes((query) => query.copyWith());
      await navigation.select(LibraryWorkspace.review);
      expect(review.session, isNot(same(current)));
      expect(review.session!.query, queue);
      expect(surface.library.query, queue);
      expect(surface.restored!.isSelecting, isTrue);
      expect(surface.positions.last!.globalItemIndex, 23);
      expect(navigation.galleryQuery, ordinary);
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query, ordinary);
      expect(surface.restored!.selection.isEmpty, isTrue);
    },
  );

  test("removing the gallery root preserves a different review scope", () async {
    const gallery = LibraryGalleryQuery(rootId: "old-gallery");
    surface.library = surface.library.copyWith(query: gallery);
    service.arrivalBoundary = BigInt.from(12);
    await navigation.select(LibraryWorkspace.review);
    await review.changeQuery(
      surface.library.query.copyWith(
        rootId: "review",
        folderRelativePath: "trip",
        organizationQueue: LibraryOrganizationQueue.deferred,
      ),
    );
    final saved = surface.library.query;
    await navigation.select(LibraryWorkspace.gallery);
    expect(surface.library.query, gallery);

    // Removing the displayed root publishes All photos before retiring scopes.
    const all = LibraryGalleryQuery();
    surface.library = surface.library.copyWith(query: all);
    await navigation.retireRoot("old-gallery");
    service.arrivalBoundary = BigInt.from(19);
    await navigation.select(LibraryWorkspace.review);
    expect(surface.library.query, saved);
    expect(review.session!.query, saved);
    expect(navigation.galleryQuery, all);
    expect(surface.restored!.isSelecting, isTrue);
    expect(surface.positions.last!.globalItemIndex, 23);
    await navigation.select(LibraryWorkspace.gallery);
    expect(surface.library.query, all);
  });

  test("only removing the scoped folder retires a suspended queue", () async {
    const gallery = LibraryGalleryQuery(rootId: "kept");
    surface.library = surface.library.copyWith(query: gallery);
    service.arrivalBoundary = BigInt.from(12);
    await navigation.select(LibraryWorkspace.review);
    await review.changeQuery(
      surface.library.query.copyWith(
        rootId: "removed",
        folderRelativePath: "trip",
        organizationQueue: LibraryOrganizationQueue.deferred,
      ),
    );
    final saved = surface.library.query;
    await navigation.select(LibraryWorkspace.gallery);
    await navigation.retireRoot("unrelated");
    await navigation.select(LibraryWorkspace.review);
    expect(surface.library.query, saved);
    await navigation.select(LibraryWorkspace.gallery);
    service.arrivalBoundary = BigInt.from(19);
    await navigation.retireRoot("removed");
    await navigation.select(LibraryWorkspace.review);
    final opened = surface.library.query;
    expect(opened.rootId, "kept");
    expect(opened.folderRelativePath, isNull);
    expect(opened.organizationQueue, LibraryOrganizationQueue.pending);
    expect(opened.newSinceAdmission, BigInt.from(19));
    expect(surface.restored!.selection.isEmpty, isTrue);
    expect(navigation.galleryQuery, gallery);
  });

  test(
    "leaving before a continuation resolves cannot open its viewer or checkpoint",
    () async {
      await navigation.select(LibraryWorkspace.review);
      final saved = Completer<LibraryReviewContinuation>();
      service.reading = () => saved.future;
      final resume = review.resume();
      final leaving = navigation.select(LibraryWorkspace.gallery);
      saved.complete(
        LibraryReviewContinuation(
          LibraryContinuationStatus.ready,
          query: surface.library.query,
          target: LibraryOrganizationTarget.fromAsset(
            surface.library.assets.single,
          ),
        ),
      );
      await resume;
      await leaving;
      expect(visible, LibraryWorkspace.gallery);
      expect(surface.opened, isEmpty);
      expect(service.starts, isEmpty);
      expect(service.checkpoints, isEmpty);
      expect(surface.library.query.organizationQueue, isNull);
    },
  );

  test(
    "Review supersedes a pending Album restoration without inheriting its scope",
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
      surface.publishing = null;
      final entering = navigation.select(LibraryWorkspace.review);
      query.complete(true);
      await Future.wait([switching, entering]);
      expect(visible, LibraryWorkspace.review);
      expect(review.isActive, isTrue);
      expect(review.session!.query.collection, isA<LibraryAllCollection>());
      expect(surface.library.query, review.session!.query);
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
    "returning to Review restores its queue, position and selection",
    () async {
      await navigation.select(LibraryWorkspace.review);
      expect(review.isActive, isTrue);
      await review.changeQuery(
        surface.library.query.copyWith(rootId: "review-source"),
      );
      final organized = surface.captureBrowse();
      await visitAlbum();
      expect(review.isActive, isFalse);
      await navigation.select(LibraryWorkspace.review);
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
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query.organizationQueue, isNull);
      expect(review.isActive, isFalse);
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

    test("Review survives a ${destination.name} visit", () async {
      await navigation.select(LibraryWorkspace.review);
      final session = review.session;
      final restored = surface.restored;
      final reads = surface.queries.length;
      await navigation.select(destination);
      expect(visible, destination);
      await navigation.select(LibraryWorkspace.review);
      expect(visible, LibraryWorkspace.review);
      expect(review.isActive, isTrue);
      expect(review.session, same(session));
      expect(surface.queries.length, reads);
      expect(surface.restored, same(restored));
    });
  }

  test(
    "failed organization restoration retains its snapshot for retry",
    () async {
      await navigation.select(LibraryWorkspace.review);
      await visitAlbum();
      surface.publishing = () async => false;
      await navigation.select(LibraryWorkspace.review);
      expect(visible, LibraryWorkspace.review);
      expect(review.isActive, isFalse);
      surface.publishing = null;
      expect(await navigation.retry(surface.queries.last), isTrue);
      expect(visible, LibraryWorkspace.review);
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

  for (final returning in [false, true]) {
    test(
      "erasing text while leaving a pending review read keeps the latest scope, return=$returning",
      () async {
        const filtered = LibraryMetadataFilter(
          imageText: "spring",
          imageTextCursor: 4,
          cameraText: "camera",
        );
        surface.library = surface.library.copyWith(
          query: const LibraryGalleryQuery(metadataFilter: filtered),
        );
        await navigation.select(LibraryWorkspace.review);
        final pending = Completer<bool>();
        surface.publishing = () => pending.future;
        final change = review.changeQuery(
          surface.library.query.copyWith(
            searchText: "summer",
            organizationQueue: LibraryOrganizationQueue.deferred,
          ),
        );
        final settings = navigation.select(LibraryWorkspace.settings);
        final current = navigation.forgetIndex(LibraryPhotoIndex.text);
        if (current != surface.library.query) {
          unawaited(review.changeQuery(current));
        }
        surface.publishing = null;
        pending.complete(true);
        await change;
        await settings;
        if (returning) await navigation.select(LibraryWorkspace.quality);
        await navigation.select(LibraryWorkspace.review);

        final query = surface.library.query;
        expect(query.searchText, "summer");
        expect(query.organizationQueue, LibraryOrganizationQueue.deferred);
        expect(query.metadataFilter.imageText, isEmpty);
        expect(query.metadataFilter.imageTextCursor, isNull);
        expect(query.metadataFilter.cameraText, "camera");
        expect(review.session?.query, query);
        expect(navigation.galleryQuery.metadataFilter.imageText, isEmpty);
        expect(navigation.pendingQuery, isNull);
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
    "album retirement can retry and retain ordinary sorting and search",
    () async {
      await visitAlbum();
      final album = surface.library.query.copyWith(
        rootId: "root",
        searchText: "filter",
        sortKey: LibraryGallerySortKey.fileName,
      );
      surface.library = surface.library.copyWith(query: album);
      surface.publishing = () async => false;
      expect(await navigation.retireAlbum("a"), isFalse);
      expect(surface.library.query, album);
      surface.publishing = null;
      expect(await navigation.retireAlbum("a"), isTrue);
      expect(
        surface.library.query,
        album.copyWith(
          collection: const LibraryGalleryCollection.library(),
          rootId: null,
        ),
      );
      expect(review.isActive, isFalse);
    },
  );

  test("a newer destination supersedes a pending album retirement", () async {
    await visitAlbum();
    final started = Completer<void>();
    final moved = Completer<bool>();
    surface.publishing = () {
      started.complete();
      return moved.future;
    };
    final retirement = navigation.retireAlbum("a");
    await started.future;
    surface.publishing = null;
    await navigation.select(LibraryWorkspace.review);
    final queue = surface.library.query;
    expect(queue.organizationQueue, LibraryOrganizationQueue.pending);
    expect(surface.library.query, queue);
    expect(review.session!.query, queue);
    await navigation.select(LibraryWorkspace.albums);
    expect(surface.library.query.collection, isA<LibraryAllCollection>());
    moved.complete(true);
    expect(await retirement, isTrue);
    expect(surface.library.query.collection, isA<LibraryAllCollection>());
  });

  test("a replacement collection survives a failed album fallback", () async {
    await visitAlbum();
    wrapAlbum();
    surface.publishing = () async => false;
    expect(await navigation.retireAlbum("a"), isFalse);
    surface.publishing = null;
    const next = LibraryGalleryQuery(
      collection: LibraryGalleryCollection.favorites(),
    );
    surface.library = surface.library.copyWith(query: next);
    await navigation.select(LibraryWorkspace.review);
    await navigation.select(LibraryWorkspace.albums);
    expect(surface.library.query, next);
  });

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
