import "dart:async";

import "package:cedarflake_ame/app/messages/ame_message.dart";
import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_organization.dart";
import "package:cedarflake_ame/features/library/domain/library_review.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_browse_workspaces.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_organization_mode.dart";
import "package:flutter_test/flutter_test.dart";

import "../../support/library_review_fixture.dart";
import "../support/library_screen_fixture.dart";

void main() {
  late ReviewServiceFixture service;
  late ReviewSurfaceFixture surface;
  late LibraryOrganizationMode mode;
  late LibraryBrowseWorkspaces navigation;
  setUp(() {
    service = ReviewServiceFixture();
    surface = ReviewSurfaceFixture();
    mode = LibraryOrganizationMode(service, surface);
    navigation = reviewWorkspaces(mode);
  });
  tearDown(() {
    navigation.dispose();
    mode.dispose();
  });

  Future<void> openWithContinuation() async {
    final ready = Completer<void>();
    void onResult() {
      if (!ready.isCompleted &&
          (mode.continuation != null || mode.problem != null)) {
        ready.complete();
      }
    }

    mode.addListener(onResult);
    try {
      await navigation.select(LibraryWorkspace.review);
      expect(mode.isActive, isTrue);
      await ready.future;
    } finally {
      mode.removeListener(onResult);
    }
  }

  test(
    "a resumed queue retains its arrival boundary across sorting and navigation",
    () async {
      service.arrivalBoundary = BigInt.from(10);
      await navigation.select(LibraryWorkspace.review);
      expect(surface.library.query.newSinceAdmission, BigInt.from(10));
      service.arrivalBoundary = BigInt.from(20);
      await mode.changeQuery(
        surface.library.query.copyWith(
          sortKey: LibraryGallerySortKey.libraryAdmission,
        ),
      );
      await mode.selectQueue(LibraryOrganizationQueue.deferred);
      expect(surface.library.query.newSinceAdmission, BigInt.from(10));
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: surface.library.query.copyWith(newSinceAdmission: null),
        target: LibraryOrganizationTarget.fromAsset(
          surface.library.assets.single,
        ),
      );
      await mode.resume();
      expect(surface.library.query.newSinceAdmission, BigInt.from(10));
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query.newSinceAdmission, isNull);
      await navigation.select(LibraryWorkspace.review);
      expect(surface.library.query.newSinceAdmission, BigInt.from(10));
    },
  );

  test(
    "review inherits sorting and preserves its visible anchor when reordered",
    () async {
      surface.library = surface.library.copyWith(
        query: surface.library.query.copyWith(
          sortKey: LibraryGallerySortKey.fileName,
          sortDirection: LibraryGallerySortDirection.ascending,
        ),
      );
      final ordinary = surface.library.query;
      await navigation.select(LibraryWorkspace.review);
      expect(surface.library.query.sortKey, ordinary.sortKey);
      expect(surface.library.query.sortDirection, ordinary.sortDirection);
      final position = surface.captureBrowse().position!;
      final sorted = surface.library.query.copyWith(
        sortKey: LibraryGallerySortKey.modifiedTime,
      );
      expect(await mode.changeQuery(sorted), isTrue);
      expect(surface.positions.last!.locationId, position.locationId);
      expect(
        surface.positions.last!.viewportFraction,
        position.viewportFraction,
      );
      expect(service.continuationQueries.last, sorted);
      expect(navigation.galleryQuery, ordinary);
      await mode.selectQueue(LibraryOrganizationQueue.deferred);
      expect(surface.positions.last, isNull);
      expect(surface.library.query.sortKey, sorted.sortKey);
    },
  );

  for (final collection in const [
    LibraryGalleryCollection.album("album"),
    LibraryGalleryCollection.favorites(),
  ]) {
    test("Review never inherits an album scope: $collection", () async {
      await navigation.select(LibraryWorkspace.albums);
      surface.library = surface.library.copyWith(
        query: surface.library.query.copyWith(collection: collection),
      );
      await navigation.select(LibraryWorkspace.review);
      expect(mode.isActive, isTrue);
      expect(mode.session!.query.collection, isA<LibraryAllCollection>());
      expect(surface.queries.last.collection, isA<LibraryAllCollection>());
      expect(service.starts, isEmpty);
      await navigation.select(LibraryWorkspace.albums);
      expect(surface.library.query.collection, collection);
    });

    test(
      "active organization cannot enter a collection: $collection",
      () async {
        await navigation.select(LibraryWorkspace.review);
        final current = mode.session;
        expect(
          await mode.changeQuery(
            surface.library.query.copyWith(collection: collection),
          ),
          isFalse,
        );
        expect(surface.library.query.collection, isA<LibraryAllCollection>());
        expect(mode.session, same(current));
      },
    );
  }

  test("library and folder queues keep their selected source scope", () async {
    await navigation.select(LibraryWorkspace.review);
    expect(surface.library.query.rootId, isNull);
    expect(surface.library.query.folderRelativePath, isNull);
    final folder = surface.library.query.copyWith(
      rootId: "root-1",
      folderRelativePath: "photos/landscapes",
      includeDescendants: true,
    );
    expect(await mode.changeQuery(folder), isTrue);
    await mode.selectQueue(LibraryOrganizationQueue.deferred);
    expect(surface.library.query.rootId, "root-1");
    expect(surface.library.query.folderRelativePath, "photos/landscapes");
    expect(surface.library.query.includeDescendants, isTrue);
    expect(mode.session!.query, surface.library.query);
    await mode.changeQuery(
      surface.library.query.copyWith(rootId: null, folderRelativePath: null),
    );
    expect(surface.library.query.rootId, isNull);
    expect(surface.library.query.folderRelativePath, isNull);
  });

  for (final (index, foreign) in const [
    LibraryGalleryQuery(rootId: "other-root"),
    LibraryGalleryQuery(rootId: "root-1", folderRelativePath: "other-folder"),
    LibraryGalleryQuery(),
    LibraryGalleryQuery(collection: LibraryGalleryCollection.favorites()),
    LibraryGalleryQuery(collection: LibraryGalleryCollection.album("old")),
  ].indexed) {
    test(
      "continuation rejects a different source scope (case $index)",
      () async {
        final original = surface.library.query.copyWith(
          rootId: "root-1",
          folderRelativePath: "photos",
        );
        surface.library = surface.library.copyWith(query: original);
        service.saved = LibraryReviewContinuation(
          LibraryContinuationStatus.ready,
          query: foreign.copyWith(
            organizationQueue: LibraryOrganizationQueue.pending,
          ),
          target: LibraryOrganizationTarget.fromAsset(
            surface.library.assets.single,
          ),
        );
        await openWithContinuation();
        expect(mode.continuation?.canResume, isFalse);
        await mode.resume();
        expect(surface.opened, isEmpty);
        expect(surface.library.query.rootId, original.rootId);
        expect(
          surface.library.query.folderRelativePath,
          original.folderRelativePath,
        );
      },
    );
  }

  test(
    "library continuation cannot narrow all folders to a saved source",
    () async {
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: surface.library.query.copyWith(
          rootId: "root-1",
          organizationQueue: LibraryOrganizationQueue.pending,
        ),
        target: LibraryOrganizationTarget.fromAsset(
          surface.library.assets.single,
        ),
      );
      await openWithContinuation();
      expect(mode.continuation?.canResume, isFalse);
      await mode.resume();
      expect(surface.library.query.rootId, isNull);
      expect(surface.opened, isEmpty);
    },
  );

  test(
    "conflict notification opens the global deferred queue and preserves ordinary context",
    () async {
      final original = surface.library.query.copyWith(
        rootId: "one-root",
        searchText: "filter",
      );
      surface.library = surface.library.copyWith(query: original);
      await navigation.select(LibraryWorkspace.review);
      await mode.showConflicts();
      expect(mode.isActive, isTrue);
      expect(mode.queue, LibraryOrganizationQueue.deferred);
      expect(surface.library.query.rootId, isNull);
      expect(surface.library.query.searchText, isEmpty);
      expect(surface.closes, 1);
      expect(service.starts, isEmpty);
      await navigation.select(LibraryWorkspace.gallery);
      expect(surface.library.query, original);
    },
  );

  test(
    "viewer-admitted representative replacement renews authority without duplicate checkpoints",
    () async {
      await navigation.select(LibraryWorkspace.review);
      mode.open(surface.library.assets.single);
      await Future<void>.delayed(Duration.zero);
      final previous = mode.current;
      final replacement = galleryAsset(
        id: "replacement",
        captureLocalTime: "2020-01-01T00:00:00",
      );
      mode.reconcileDisplayedAsset(replacement);
      mode.adoptDisplayedAsset(replacement);
      await Future<void>.delayed(Duration.zero);
      expect(mode.current, isNot(same(previous)));
      expect(service.checkpoints, hasLength(2));
      expect(service.checkpoints.last.target.locationId, "replacement");
      expect(mode.session!.owns(previous!), isFalse);
    },
  );

  test(
    "entry does not wait for continuation and catalog updates admit completed reads",
    () async {
      final old = Completer<LibraryReviewContinuation>();
      var reads = 0;
      service.saved = const LibraryReviewContinuation(
        LibraryContinuationStatus.emptyScope,
      );
      service.reading = () async => ++reads == 1 ? old.future : service.saved;
      final statuses = <LibraryContinuationStatus?>[];
      mode.addListener(() => statuses.add(mode.continuation?.status));
      final entering = navigation.select(LibraryWorkspace.review);
      await entering;
      expect(mode.busy, isFalse);
      expect(old.isCompleted, isFalse);
      final updates = List.generate(20, (_) => mode.refreshContinuation());
      expect(reads, 1);
      old.complete(
        const LibraryReviewContinuation(LibraryContinuationStatus.noActivity),
      );
      await Future.wait(updates);
      expect(reads, 2);
      expect(statuses, contains(LibraryContinuationStatus.noActivity));
      expect(mode.continuation?.status, LibraryContinuationStatus.emptyScope);
    },
  );

  test(
    "a late continuation failure from another scope cannot replace the active result",
    () async {
      final old = Completer<LibraryReviewContinuation>();
      var reads = 0;
      service.reading = () async => ++reads == 1 ? old.future : service.saved;
      await navigation.select(LibraryWorkspace.review);
      await mode.changeQuery(
        surface.library.query.copyWith(rootId: "another-root"),
      );
      old.completeError(StateError("retired scope"));
      await mode.refreshContinuation();
      expect(mode.problem, isNull);
      expect(service.continuationQueries.last?.rootId, "another-root");
      expect(mode.continuation?.status, LibraryContinuationStatus.noActivity);
    },
  );

  test(
    "switching queues starts no activity and Gallery restores its own scope",
    () async {
      final query = surface.library.query.copyWith(
        sortKey: LibraryGallerySortKey.fileName,
        sortDirection: LibraryGallerySortDirection.ascending,
      );
      surface.library = surface.library.copyWith(query: query);
      await openWithContinuation();
      expect(mode.queue, LibraryOrganizationQueue.pending);
      expect(mode.continuation?.canResume, isFalse);
      await mode.selectQueue(LibraryOrganizationQueue.ignored);
      expect(mode.queue, LibraryOrganizationQueue.ignored);
      expect(service.starts, isEmpty);
      await navigation.select(LibraryWorkspace.gallery);
      expect(mode.isActive, isFalse);
      expect(surface.library.query, query);
      expect(surface.restored!.selection.isEmpty, isTrue);
      expect(surface.restored!.isSelecting, isFalse);
      expect(surface.positions.last, isNull);
      await navigation.select(LibraryWorkspace.review);
      expect(mode.queue, LibraryOrganizationQueue.ignored);
      expect(surface.restored!.selection.includedAssetIds, {
        surface.library.assets.first.assetId,
      });
      expect(surface.positions.last!.globalItemIndex, 23);
      expect(surface.positions.last!.itemFraction, .3);
      expect(surface.positions.last!.viewportFraction, .4);
    },
  );

  test("a replacement query cannot take over a continuation lookup", () async {
    await navigation.select(LibraryWorkspace.review);
    final queue = surface.library.query;
    final saved = Completer<LibraryReviewContinuation>();
    service.reading = () => saved.future;
    final resume = mode.resume();
    final replacement = mode.changeQuery(queue.copyWith(searchText: "cat"));
    expect(await replacement, isFalse);
    expect(mode.busy, isTrue);
    final target = LibraryOrganizationTarget.fromAsset(
      surface.library.assets.single,
    );
    saved.complete(
      LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: queue,
        target: target,
      ),
    );
    await resume;
    expect(surface.library.query, queue);
    expect(surface.opened.single.assetId, target.assetId);
    expect(mode.busy, isFalse);
  });

  test(
    "resume restores the saved queue and identity within the current folder",
    () async {
      surface.library = surface.library.copyWith(
        query: surface.library.query.copyWith(
          rootId: "root-1",
          folderRelativePath: "photos",
        ),
      );
      final target = LibraryOrganizationTarget.fromAsset(
        surface.library.assets.single,
      );
      final savedScope = surface.library.query.copyWith(
        organizationQueue: LibraryOrganizationQueue.deferred,
        searchText: "saved",
      );
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: savedScope,
        target: target,
      );
      await navigation.select(LibraryWorkspace.review);
      await mode.resume();
      await Future<void>.delayed(Duration.zero);
      expect(surface.targets.last, target);
      expect(
        surface.library.query,
        savedScope.copyWith(newSinceAdmission: service.arrivalBoundary),
      );
      expect(surface.opened.single.assetId, target.assetId);
      expect(service.checkpoints.single.target, target);
    },
  );

  test(
    "new arrivals update continuation availability without moving the open image",
    () async {
      await navigation.select(LibraryWorkspace.review);
      mode.open(surface.library.assets.single);
      await Future<void>.delayed(Duration.zero);
      final entry = mode.current;
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: surface.library.query,
        target: LibraryOrganizationTarget.fromAsset(
          surface.library.assets.single,
        ),
      );
      await mode.refreshContinuation();
      expect(mode.current, same(entry));
      expect(surface.opened, isEmpty);
      expect(service.checkpoints, hasLength(1));
    },
  );

  test("save completion advances only its current committed entry", () async {
    await navigation.select(LibraryWorkspace.review);
    mode.open(surface.library.assets.single);
    await Future<void>.delayed(Duration.zero);
    final entry = mode.current!;
    await mode.afterSave(entry);
    expect(surface.closes, 0);
    mode.session!.accept(
      entry,
      LibraryReviewReceipt(
        LibraryOrganizationReceipt(
          operationId: "saved",
          revision: BigInt.two,
          changedGroups: 1,
        ),
        service.checkpoints.last.position.next(),
      ),
    );
    service.saved = const LibraryReviewContinuation(
      LibraryContinuationStatus.emptyScope,
    );
    await mode.afterSave(entry);
    expect(surface.closes, 1);
    expect(mode.current, isNull);
  });

  test(
    "closing the viewer during continuation loading cannot reopen it",
    () async {
      await navigation.select(LibraryWorkspace.review);
      mode.open(surface.library.assets.single);
      await Future<void>.delayed(Duration.zero);
      final entry = mode.current!;
      mode.session!.accept(
        entry,
        LibraryReviewReceipt(
          LibraryOrganizationReceipt(
            operationId: "saved",
            revision: BigInt.two,
            changedGroups: 1,
          ),
          service.checkpoints.last.position.next(),
        ),
      );
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: surface.library.query,
        target: entry.target,
      );
      final publish = Completer<bool>();
      surface.publishing = () => publish.future;
      final advance = mode.afterSave(entry);
      await Future<void>.delayed(Duration.zero);
      mode.closeCurrent();
      publish.complete(true);
      await advance;
      expect(surface.opened, isEmpty);
    },
  );

  test("workspace and queue failures retry only their own command", () async {
    final gallery = surface.library.query;
    surface.publishing = () async => throw StateError("query failed");
    await navigation.select(LibraryWorkspace.review);
    final failed = navigation.pendingQuery!;
    expect(failed.organizationQueue, LibraryOrganizationQueue.pending);
    expect(mode.isActive, isFalse);
    surface.publishing = null;
    expect(await navigation.retry(failed), isTrue);
    expect(mode.isActive, isTrue);
    surface.publishing = () async => throw StateError("query failed");
    await mode.selectQueue(LibraryOrganizationQueue.deferred);
    expect(mode.problem, AmeLabel.organizationScopeFailed);
    expect(navigation.pendingQuery, isNull);
    surface.publishing = null;
    await mode.retry();
    expect(mode.queue, LibraryOrganizationQueue.deferred);
    expect(mode.problem, isNull);
    surface.publishing = () async => throw StateError("query failed");
    await navigation.select(LibraryWorkspace.gallery);
    expect(navigation.pendingQuery, gallery);
    expect(mode.isActive, isFalse);
    surface.publishing = null;
    expect(await navigation.retry(gallery), isTrue);
    expect(surface.library.query, gallery);
    expect(navigation.pendingQuery, isNull);
  });

  test(
    "a failed resume can retry the same workflow and keeps ordinary context",
    () async {
      await navigation.select(LibraryWorkspace.review);
      service.saved = LibraryReviewContinuation(
        LibraryContinuationStatus.ready,
        query: surface.library.query,
        target: LibraryOrganizationTarget.fromAsset(
          surface.library.assets.single,
        ),
      );
      surface.publishing = () async => false;
      await mode.resume();
      expect(mode.problem, isNotNull);
      expect(surface.opened, isEmpty);
      surface.publishing = null;
      await mode.retry();
      expect(surface.opened, hasLength(1));
      expect(mode.problem, isNull);
    },
  );
}
