import "dart:async";

import "package:cedarflake_ame/features/library/application/library_catalog_publication.dart";
import "package:cedarflake_ame/features/library/application/library_query_projection.dart";
import "package:cedarflake_ame/features/library/application/library_query_refresh.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "deferred selection survives passive refresh but is consumed once",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      addTearDown(owner.dispose);
      final intent = owner.captureUserIntent();
      await owner.refreshCommitted(
        () async => LibraryQueryUpdateOutcome.applied,
      );
      expect(
        await owner.runForIntent(
          intent,
          () async => LibraryQueryUpdateOutcome.applied,
        ),
        LibraryQueryUpdateOutcome.applied,
      );
      expect(
        await owner.runForIntent(intent, () async => fail("selection reused")),
        LibraryQueryUpdateOutcome.superseded,
      );
    },
  );

  test(
    "newer user requests retire deferred selection even when their values repeat",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      addTearDown(owner.dispose);
      final intent = owner.captureUserIntent();
      for (var i = 0; i < 2; i += 1) {
        await owner.runUser(() async => LibraryQueryUpdateOutcome.applied);
      }
      expect(
        await owner.runForIntent(intent, () async => fail("stale selection")),
        LibraryQueryUpdateOutcome.superseded,
      );
    },
  );

  test("selection requires its live originating owner", () async {
    final owner = LibraryQueryRefreshCoordinator(
      LibraryCatalogPublicationCoordinator(),
    );
    final other = LibraryQueryRefreshCoordinator(
      LibraryCatalogPublicationCoordinator(),
    );
    addTearDown(other.dispose);
    final intent = owner.captureUserIntent();
    expect(
      await other.runForIntent(intent, () async => fail("foreign selection")),
      LibraryQueryUpdateOutcome.superseded,
    );
    owner.dispose();
    expect(
      await owner.runForIntent(intent, () async => fail("disposed selection")),
      LibraryQueryUpdateOutcome.superseded,
    );
  });

  test("invalidation releases its waiter before the read finishes", () async {
    final owner = LibraryQueryRefreshCoordinator(
      LibraryCatalogPublicationCoordinator(),
    );
    addTearDown(owner.dispose);
    final read = Completer<LibraryQueryUpdateOutcome>();
    LibraryQueryUpdateOutcome? outcome;
    final result = owner.runUser(() => read.future);
    unawaited(result.then((value) => outcome = value));

    owner.invalidate();
    await Future<void>.delayed(Duration.zero);
    expect(outcome, LibraryQueryUpdateOutcome.superseded);
    expect(read.isCompleted, isFalse);
    expect(
      await owner.runPassive(() async => LibraryQueryUpdateOutcome.applied),
      LibraryQueryUpdateOutcome.applied,
    );

    read.completeError(StateError("late retired failure"));
    await Future<void>.delayed(Duration.zero);
    expect(await result, LibraryQueryUpdateOutcome.superseded);
  });

  test("a replacement owns admission while the old read finishes", () async {
    final owner = LibraryQueryRefreshCoordinator(
      LibraryCatalogPublicationCoordinator(),
    );
    addTearDown(owner.dispose);
    final oldRead = Completer<LibraryQueryUpdateOutcome>();
    final newRead = Completer<LibraryQueryUpdateOutcome>();
    LibraryQueryUpdateOutcome? oldOutcome;
    final oldResult = owner.runUser(() => oldRead.future);
    unawaited(oldResult.then((value) => oldOutcome = value));
    final newResult = owner.runUser(() => newRead.future);
    await Future<void>.delayed(Duration.zero);
    expect(oldOutcome, LibraryQueryUpdateOutcome.superseded);
    expect(oldRead.isCompleted, isFalse);

    oldRead.complete(LibraryQueryUpdateOutcome.applied);
    await Future<void>.delayed(Duration.zero);
    expect(await oldResult, LibraryQueryUpdateOutcome.superseded);
    expect(
      await owner.runPassive(() async => fail("competing passive read")),
      LibraryQueryUpdateOutcome.busy,
    );
    newRead.complete(LibraryQueryUpdateOutcome.applied);
    expect(await newResult, LibraryQueryUpdateOutcome.applied);
  });

  for (final committed in [false, true]) {
    test(
      "user replacement ${committed ? 'renews committed' : 'retires current'} refresh without waiting for old I/O",
      () async {
        final owner = LibraryQueryRefreshCoordinator(
          LibraryCatalogPublicationCoordinator(),
        );
        addTearDown(owner.dispose);
        final oldRead = Completer<LibraryQueryUpdateOutcome>();
        final userRead = Completer<LibraryQueryUpdateOutcome>();
        var reads = 0;
        Future<LibraryQueryUpdateOutcome> read() {
          reads += 1;
          return reads == 1
              ? oldRead.future
              : Future.value(LibraryQueryUpdateOutcome.applied);
        }

        final refresh = committed
            ? owner.refreshCommitted(read)
            : owner.recoverCurrent(read);
        await Future<void>.delayed(Duration.zero);
        expect(reads, 1);
        final user = owner.runUser(() => userRead.future);
        await Future<void>.delayed(Duration.zero);
        expect(reads, 1);
        expect(oldRead.isCompleted, isFalse);
        userRead.complete(LibraryQueryUpdateOutcome.applied);
        expect(await user, LibraryQueryUpdateOutcome.applied);
        expect(await refresh, committed);
        expect(reads, committed ? 2 : 1);
        expect(oldRead.isCompleted, isFalse);
        oldRead.completeError(StateError("late superseded failure"));
        await Future<void>.delayed(Duration.zero);
      },
    );
  }

  test("later position input renews the committed read obligation", () async {
    final projections = LibraryQueryProjections();
    final owner = LibraryQueryRefreshCoordinator(
      LibraryCatalogPublicationCoordinator(),
      projections,
    );
    addTearDown(owner.dispose);
    final first = Completer<LibraryQueryUpdateOutcome>();
    var reads = 0;
    final result = owner.refreshCommitted(() {
      reads += 1;
      return reads == 1
          ? first.future
          : Future.value(LibraryQueryUpdateOutcome.applied);
    });
    await Future<void>.delayed(Duration.zero);
    projections.invalidatePosition();
    first.complete(LibraryQueryUpdateOutcome.superseded);
    expect(await result, isTrue);
    expect(reads, 2);
  });

  test(
    "committed refresh waits for an active passive query and admits no competing refresh",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      addTearDown(owner.dispose);
      final passiveResult = Completer<LibraryQueryUpdateOutcome>();
      final passive = owner.runPassive(() => passiveResult.future);
      var reads = 0;
      final refreshed = owner.refreshCommitted(() async {
        reads += 1;
        return LibraryQueryUpdateOutcome.applied;
      });
      await Future<void>.delayed(Duration.zero);
      expect(reads, 0);
      expect(
        await owner.runPassive(() => throw StateError("competing read")),
        LibraryQueryUpdateOutcome.busy,
      );
      passiveResult.complete(LibraryQueryUpdateOutcome.applied);
      await passive;
      expect(await refreshed, isTrue);
      expect(reads, 1);
    },
  );

  test(
    "exclusive publication replacement is awaited before a fresh attempt",
    () async {
      final publications = LibraryCatalogPublicationCoordinator();
      final owner = LibraryQueryRefreshCoordinator(publications);
      addTearDown(owner.dispose);
      addTearDown(publications.dispose);
      final first = Completer<LibraryQueryUpdateOutcome>();
      var reads = 0;
      final refreshed = owner.refreshCommitted(() {
        reads += 1;
        return reads == 1
            ? first.future
            : Future.value(LibraryQueryUpdateOutcome.applied);
      });
      await Future<void>.delayed(Duration.zero);
      final publication = publications.reserve()!;
      owner.invalidate();
      await Future<void>.delayed(Duration.zero);
      expect(reads, 1);
      publications.release(publication);
      expect(await refreshed, isTrue);
      expect(reads, 2);
      expect(first.isCompleted, isFalse);
      first.completeError(StateError("late superseded failure"));
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    "a non-replaced failure or superseded attempt is not retried or accepted",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      addTearDown(owner.dispose);
      var reads = 0;
      for (final outcome in [
        LibraryQueryUpdateOutcome.failed,
        LibraryQueryUpdateOutcome.superseded,
        LibraryQueryUpdateOutcome.busy,
      ]) {
        expect(
          await owner.refreshCommitted(() async {
            reads += 1;
            return outcome;
          }),
          isFalse,
        );
      }
      expect(reads, 3);
    },
  );

  test(
    "an exception releases committed admission for the next request",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      addTearDown(owner.dispose);
      await expectLater(
        owner.refreshCommitted(() => throw StateError("query failure")),
        throwsStateError,
      );
      expect(
        await owner.refreshCommitted(
          () async => LibraryQueryUpdateOutcome.applied,
        ),
        isTrue,
      );
      expect(
        await owner.runPassive(() async => LibraryQueryUpdateOutcome.applied),
        LibraryQueryUpdateOutcome.applied,
      );
    },
  );

  test(
    "disposal resolves retired and current attempts and queued refresh obligations",
    () async {
      final owner = LibraryQueryRefreshCoordinator(
        LibraryCatalogPublicationCoordinator(),
      );
      final retiredResult = Completer<LibraryQueryUpdateOutcome>();
      final currentResult = Completer<LibraryQueryUpdateOutcome>();
      final first = owner.refreshCommitted(() => retiredResult.future);
      await Future<void>.delayed(Duration.zero);
      final user = owner.runUser(() => currentResult.future);
      final queued = owner.refreshCommitted(
        () => throw StateError("disposed query"),
      );
      owner.dispose();
      expect(await first, isFalse);
      expect(await queued, isFalse);
      expect(await user, LibraryQueryUpdateOutcome.superseded);
      retiredResult.completeError(StateError("late retired failure"));
      currentResult.complete(LibraryQueryUpdateOutcome.applied);
      await Future<void>.delayed(Duration.zero);
    },
  );
}
