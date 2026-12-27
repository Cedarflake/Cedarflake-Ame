import "package:cedarflake_ame/features/library/application/library_browse_admission.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_state.dart";
import "package:flutter_test/flutter_test.dart";

import "../support/retained_scan_fixture.dart";

void main() {
  const loading = LibraryQueryLoading(LibraryGalleryQuery(searchText: "20"));
  bool canChangeScope(LibraryState state) =>
      LibraryBrowseAdmission(state).canChangeScope;

  test(
    "a query read does not block typing with no task or a retained task",
    () {
      expect(
        canChangeScope(const LibraryState(queryActivity: loading)),
        isTrue,
      );
      for (final status in [
        LibraryStatus.paused,
        LibraryStatus.failed,
        LibraryStatus.completed,
      ]) {
        expect(
          canChangeScope(
            LibraryState(
              queryActivity: loading,
              primaryScan: LibraryPrimaryScanSnapshot(
                status: status,
                taskKind: LibraryTaskKind.import,
                scanId: "retained",
              ),
            ),
          ),
          isTrue,
          reason: status.name,
        );
      }
    },
  );

  test("an initial import without published rows blocks another scope", () {
    for (final status in [
      LibraryStatus.choosingDirectory,
      LibraryStatus.scanning,
      LibraryStatus.pausing,
      LibraryStatus.cancelling,
      LibraryStatus.refreshing,
    ]) {
      expect(
        canChangeScope(
          LibraryState(
            queryActivity: loading,
            primaryScan: LibraryPrimaryScanSnapshot(
              status: status,
              taskKind: LibraryTaskKind.import,
              scanId: "active",
            ),
          ),
        ),
        isFalse,
        reason: status.name,
      );
    }
  });

  test("uncommitted removal and failed committed display retain exclusion", () {
    expect(
      canChangeScope(
        const LibraryState(
          status: LibraryStatus.removing,
          taskKind: LibraryTaskKind.remove,
          queryActivity: loading,
        ),
      ),
      isFalse,
    );
    for (final activity in [loading, const LibraryQueryIdle()]) {
      expect(
        canChangeScope(
          LibraryState(
            status: LibraryStatus.failed,
            taskKind: LibraryTaskKind.remove,
            isRemovalCommitted: true,
            queryActivity: activity,
          ),
        ),
        isFalse,
      );
    }
  });

  test("time navigation retains its existing exclusion", () {
    for (final activity in [loading, const LibraryQueryIdle()]) {
      expect(
        canChangeScope(
          LibraryState(timeRead: LibraryTimeRead.seek, queryActivity: activity),
        ),
        isFalse,
      );
    }
  });

  test("uncommitted removal failure permits another search", () {
    expect(
      canChangeScope(
        const LibraryState(
          status: LibraryStatus.failed,
          taskKind: LibraryTaskKind.remove,
          queryActivity: loading,
        ),
      ),
      isTrue,
    );
  });

  test("idle and failed queries preserve ordinary task availability", () {
    for (final status in [
      LibraryStatus.empty,
      LibraryStatus.completed,
      LibraryStatus.paused,
      LibraryStatus.failed,
      LibraryStatus.cancelled,
    ]) {
      expect(
        canChangeScope(LibraryState(status: status)),
        isTrue,
        reason: status.name,
      );
    }
    expect(
      canChangeScope(
        const LibraryState(
          queryActivity: LibraryQueryFailed(
            requestedQuery: LibraryGalleryQuery(searchText: "bad"),
            message: "unavailable",
          ),
        ),
      ),
      isTrue,
    );
    expect(
      canChangeScope(const LibraryState(status: LibraryStatus.scanning)),
      isFalse,
    );
    expect(
      canChangeScope(const LibraryState(status: LibraryStatus.refreshing)),
      isFalse,
    );
  });

  for (final status in [
    LibraryStatus.scanning,
    LibraryStatus.pausing,
    LibraryStatus.cancelling,
  ]) {
    test("$status requires a published catalog for browsing", () {
      final state = const LibraryState(
        roots: [retainedScanRoot],
      ).copyWith(status: status);
      final unpublished = LibraryBrowseAdmission(state);
      expect(unpublished.canBrowse, isFalse);
      expect(unpublished.canReadPage, isFalse);
      expect(unpublished.canNavigateTime, isFalse);
      expect(unpublished.canChangeScope, isFalse);

      final published = LibraryBrowseAdmission(
        state.copyWith(roots: [retainedScanRoot, otherPublishedRoot]),
      );
      expect(published.canBrowse, isTrue);
      expect(published.canReadPage, isTrue);
      expect(published.canNavigateTime, isTrue);
      expect(published.canChangeScope, isTrue);
      expect(state.isBusy, isTrue);
    });
  }

  test("pending query reads exclude paging but permit a newer query", () {
    final admission = LibraryBrowseAdmission(
      const LibraryState(roots: [otherPublishedRoot]).copyWith(
        queryActivity: const LibraryQueryLoading(
          LibraryGalleryQuery(rootId: "other"),
        ),
      ),
    );
    expect(admission.canBrowse, isFalse);
    expect(admission.canReadPage, isFalse);
    expect(admission.canNavigateTime, isFalse);
    expect(admission.canChangeScope, isTrue);
  });

  test("a prepared removal or committed reload still excludes browsing", () {
    for (final state in [
      const LibraryState(roots: [otherPublishedRoot]).copyWith(
        status: LibraryStatus.removing,
        taskKind: LibraryTaskKind.remove,
      ),
      const LibraryState(roots: [otherPublishedRoot]).copyWith(
        status: LibraryStatus.failed,
        taskKind: LibraryTaskKind.remove,
        isRemovalCommitted: true,
      ),
    ]) {
      final admission = LibraryBrowseAdmission(state);
      expect(admission.canBrowse, isFalse);
      expect(admission.canReadPage, isFalse);
    }
  });

  test("time reads retain their explicit query supersession boundary", () {
    final admission = LibraryBrowseAdmission(
      const LibraryState(
        roots: [otherPublishedRoot],
        timeRead: LibraryTimeRead.seek,
      ),
    );
    expect(admission.canBrowse, isFalse);
    expect(admission.canReadPage, isFalse);
    expect(admission.canNavigateTime, isFalse);
    expect(admission.canChangeScope, isFalse);
  });

  test(
    "a passive time read yields to scope changes without allowing another page",
    () {
      const admission = LibraryBrowseAdmission(
        LibraryState(
          roots: [otherPublishedRoot],
          timeRead: LibraryTimeRead.prefetch,
        ),
      );
      expect(admission.canChangeScope, isTrue);
      expect(admission.canReadPage, isFalse);
      expect(admission.canRefreshInBackground, isFalse);
    },
  );

  for (final stage in [
    LibraryScanPublication.reloadPending,
    LibraryScanPublication.confirmationPending,
  ]) {
    test("a $stage scan keeps a published root available", () {
      final primary = LibraryPrimaryScanSnapshot(
        status: LibraryStatus.refreshing,
        publication: stage,
        taskKind: LibraryTaskKind.import,
      );
      final initial = LibraryState(primaryScan: primary);
      expect(LibraryBrowseAdmission(initial).canChangeScope, isFalse);
      final published = initial.copyWith(roots: [otherPublishedRoot]);
      expect(LibraryBrowseAdmission(published).canChangeScope, isTrue);
      expect(published.isBusy, isTrue);
      final switching = published.copyWith(
        queryActivity: const LibraryQueryLoading(LibraryGalleryQuery()),
      );
      expect(LibraryBrowseAdmission(switching).canChangeScope, isTrue);
      expect(LibraryBrowseAdmission(switching).canBrowse, isFalse);
    });
  }
}
