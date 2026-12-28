import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:cedarflake_ame/app/ame_app.dart";
import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/features/library/application/library_catalog.dart";
import "package:cedarflake_ame/features/library/application/library_controller.dart";
import "package:cedarflake_ame/features/library/application/library_organization.dart";
import "package:cedarflake_ame/features/library/application/library_review.dart";
import "package:cedarflake_ame/features/library/application/library_scanner.dart";
import "package:cedarflake_ame/features/library/application/library_semantic_search.dart";
import "package:cedarflake_ame/features/library/application/ports/library_semantic_search.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/domain/library_rule_albums.dart";
import "package:cedarflake_ame/features/library/domain/library_semantic_search.dart";
import "package:cedarflake_ame/features/library/domain/library_view_preferences.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_search.dart";
import "package:cedarflake_ame/features/library/presentation/library_search_notifications.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_search_bar.dart";

import "../../../../support/application_test_bindings.dart";
import "../../../../support/localized_test_app.dart";
import "../../support/library_organization_fixture.dart";
import "../../support/library_review_fixture.dart";
import "../support/library_screen_fixture.dart";

void main() {
  testWidgets("clearing a pending review search restores the current queue", (
    tester,
  ) async {
    final workbench = await _mountWorkbench(tester);
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("organize-review")));
    await tester.pumpAndSettle();
    final search = workbench.search;
    final queue = workbench.container.read(libraryControllerProvider).query;
    expect(queue.organizationQueue, LibraryOrganizationQueue.pending);
    search.text.text = "cat";
    await search.submit();
    await tester.pumpAndSettle();
    expect(
      workbench.container.read(libraryControllerProvider).query.searchText,
      "cat",
    );

    final held = workbench.catalog.holdNextRead();
    search.text.text = "cats";
    final old = search.submit();
    await tester.pump();
    expect(workbench.catalog.loadQueries.last.searchText, "cats");
    expect(
      tester.widget<LibrarySearchBar>(find.byType(LibrarySearchBar)).enabled,
      isTrue,
    );
    await search.clear();
    expect(workbench.container.read(libraryControllerProvider).query, queue);
    held.complete();
    await old;
    await tester.pumpAndSettle();
    expect(search.text.text, isEmpty);
    expect(workbench.container.read(libraryControllerProvider).query, queue);
    expect(find.byKey(const Key("library-review-toolbar")), findsOneWidget);
  });

  testWidgets("returning during content cleanup keeps the new gallery search", (
    tester,
  ) async {
    final service = _Service();
    final workbench = await _mountWorkbench(tester, service: service);
    final search = workbench.search;
    search.text.text = "red fox";
    final first = search.submit();
    await tester.pump();
    service.requests.single.result.complete(_results("fox"));
    await first;
    await tester.pumpAndSettle();
    final published = workbench.container.read(libraryControllerProvider).query;
    expect(published.semanticResults?.id, "fox");
    final cleanup = workbench.catalog.holdNextRead();
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pump();
    expect(
      workbench.container.read(libraryControllerProvider).isRefreshingQuery,
      isTrue,
    );
    await tester.tap(find.byKey(const Key("workbench-gallery")));
    await tester.pump();
    final restored = workbench.container.read(libraryControllerProvider);
    expect(restored.isRefreshingQuery, isFalse);
    expect(restored.query, published);
    expect(search.text.text, "red fox");
    search.text.text = "blue sky";
    cleanup.complete();
    await tester.pump(const Duration(milliseconds: 250));
    expect(service.requests, hasLength(2));
    service.requests.last.result.complete(_results("sky"));
    await tester.pumpAndSettle();
    expect(search.text.text, "blue sky");
    expect(
      workbench.container
          .read(libraryControllerProvider)
          .query
          .semanticResults
          ?.id,
      "sky",
    );
    await tester.tap(find.byKey(const Key("workbench-duplicates")));
    await tester.pumpAndSettle();
    expect(
      workbench.container.read(libraryControllerProvider).query.semanticResults,
      isNull,
    );
    expect(search.active, isFalse);
  });

  testWidgets(
    "a saved description re-runs in its original scope without a frozen manifest",
    (tester) async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      final album = (id: BigInt.one, revision: BigInt.one, name: "Spring");
      final criteria = LibraryRuleCriteria.capture(
        fixture.query.copyWith(
          semanticResults: _results("old"),
          metadataFilter: const LibraryMetadataFilter(extensions: ["png"]),
        ),
        description: "cherry blossoms",
      )!;
      expect(criteria.query.semanticResults, isNull);
      final pending = fixture.search.openRule(() async => criteria.open(album));
      await tester.pump();
      final scope = fixture.service.scopes.single;
      expect(scope.rootId, fixture.query.rootId);
      expect(scope.metadataFilter.extensions, ["png"]);
      expect(scope.semanticResults, isNull);
      fixture.service.requests.single.result.complete(_results("current"));
      await pending;
      expect(fixture.query.semanticResults?.id, "current");
      expect(fixture.search.storable?.description, "cherry blossoms");
      expect(fixture.search.storable?.query, criteria.query);
      final ordinary = LibraryRuleCriteria.scopeAfterLeaving(
        fixture.query,
        fixture.query.copyWith(
          collection: const LibraryGalleryCollection.favorites(),
          rootId: null,
          folderRelativePath: null,
        ),
      )!;
      expect(ordinary.collection, isA<LibraryFavoritesCollection>());
      expect(ordinary.semanticResults, isNull);
      expect(ordinary.metadataFilter.isActive, isFalse);
      final delayed = Completer<LibraryGalleryQuery>();
      final old = fixture.search.openRule(() => delayed.future);
      fixture.search.adopt(const LibraryGalleryQuery(searchText: "rain"));
      delayed.completeError(const LibraryRuleFailure("rule_album_changed"));
      await old;
      expect(fixture.text.text, "rain");
      expect(fixture.service.requests, hasLength(1));
    },
  );
  testWidgets("focus and caret changes preserve the current search", (
    tester,
  ) async {
    final fixture = _Fixture();
    try {
      fixture.search.findRelated(
        galleryAsset(id: "reference", captureLocalTime: "2026-11-08T10:00:00"),
      );
      await tester.pumpWidget(
        LocalizedTestApp(
          home: Scaffold(
            body: LibrarySearchBar(
              controller: fixture.text,
              enabled: true,
              discovery: fixture.search,
            ),
          ),
        ),
      );
      fixture.service.requests.single.result.complete(_results("related"));
      await tester.pump();
      await tester.tap(find.byType(TextField));
      await tester.pump(const Duration(milliseconds: 300));
      expect(fixture.search.related, isTrue);
      expect(fixture.query.semanticResults?.id, "related");
      expect(fixture.service.requests, hasLength(1));

      fixture.text.text = "fox";
      await tester.pump(const Duration(milliseconds: 250));
      fixture.service.requests.last.result.complete(_results("text"));
      await tester.pump();
      fixture.text.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(fixture.query.semanticResults?.id, "text");
      expect(fixture.service.requests, hasLength(2));
      expect(fixture.search.loading, isFalse);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.dispose();
    }
  });

  for (final related in [false, true]) {
    testWidgets(
      "acknowledging a failed ${related ? 'related' : 'text'} search clears only its current request",
      (tester) async {
        final container = ProviderContainer();
        final feedback = LibrarySearchNotifications(
          container.read(ameNotificationControllerProvider.notifier),
        );
        final fixture = _Fixture(onFailure: feedback.setFailure);
        try {
          fixture.query = fixture.query.copyWith(
            metadataFilter: const LibraryMetadataFilter(extensions: ["png"]),
          );
          if (related) {
            fixture.search.findRelated(
              galleryAsset(
                id: "reference",
                captureLocalTime: "2026-11-08T10:00:00",
              ),
            );
          } else {
            fixture.text.text = "fox";
          }
          await tester.pump(const Duration(milliseconds: 250));
          const failure = LibrarySemanticFailure("semantic_model_unavailable");
          fixture.service.requests.single.result.completeError(failure);
          await tester.pump();
          final old = container
              .read(ameNotificationControllerProvider)
              .current!;
          expect(fixture.search.active, isTrue);

          fixture.service.retryGate = Completer<void>();
          final retry = feedback.retry(old, fixture.search);
          await tester.pump();
          expect(fixture.search.loading, isTrue);
          await fixture.search.retry();
          expect(fixture.service.retries, 1);
          expect(fixture.service.requests, hasLength(1));
          fixture.service.retryGate!.complete();
          await tester.pump();
          await feedback.acknowledge(old, fixture.search);
          expect(fixture.search.active, isTrue);
          expect(fixture.search.loading, isTrue);
          fixture.service.requests.last.result.completeError(failure);
          await retry;
          await feedback.retry(old, fixture.search);
          expect(fixture.service.retries, 1);
          await feedback.acknowledge(old, fixture.search);
          expect(fixture.search.active, isTrue);

          final current = container
              .read(ameNotificationControllerProvider)
              .current!;
          await feedback.acknowledge(current, fixture.search);
          expect(fixture.search.active, isFalse);
          expect(fixture.text.text, isEmpty);
          expect(fixture.search.referenceName, isNull);
          expect(fixture.search.error, isNull);
          expect(fixture.query.semanticResults, isNull);
          expect(fixture.query.rootId, "root-a");
          expect(fixture.query.folderRelativePath, "animals");
          expect(fixture.query.metadataFilter.extensions, ["png"]);
          expect(
            container.read(ameNotificationControllerProvider).current,
            isNull,
          );
        } finally {
          fixture.dispose();
          container.dispose();
        }
      },
    );
  }

  testWidgets(
    "superseded search cannot replace results or report an old error",
    (tester) async {
      final fixture = _Fixture();
      try {
        fixture.text.text = "红色的伞";
        await tester.pump(const Duration(milliseconds: 250));
        final old = fixture.service.requests.single;
        final adoptPreviousQueue = fixture.search.prepareAdoption(
          const LibraryGalleryQuery(
            searchText: "previous",
            organizationQueue: LibraryOrganizationQueue.pending,
          ),
        );
        fixture.text.text = "蓝天";
        adoptPreviousQueue();
        expect(fixture.text.text, "蓝天");
        await tester.pump(const Duration(milliseconds: 250));
        final current = fixture.service.requests.last;
        current.result.complete(_results("current"));
        await tester.pump();
        old.result.completeError(const LibrarySemanticFailure("old_failure"));
        await tester.pump();
        expect(old.cancelled, isTrue);
        expect(fixture.query.semanticResults?.id, "current");
        expect(fixture.search.loading, isFalse);
        expect(fixture.errors.whereType<LibrarySemanticFailure>(), isEmpty);
        expect(old.disposed && current.disposed, isTrue);
      } finally {
        fixture.dispose();
      }
    },
  );

  testWidgets("late native preparation cannot cancel the current search", (
    tester,
  ) async {
    final fixture = _Fixture();
    final preparation = Completer<void>();
    fixture.service.nextPreparation = preparation;
    try {
      fixture.text.text = "红色的伞";
      await tester.pump(const Duration(milliseconds: 250));
      fixture.text.text = "蓝天";
      await tester.pump(const Duration(milliseconds: 250));
      preparation.complete();
      await tester.pump();
      final current = fixture.service.requests.singleWhere(
        (request) => !request.disposed,
      );
      current.result.complete(_results("current"));
      await tester.pump();
      expect(fixture.query.semanticResults?.id, "current");
      expect(fixture.search.loading, isFalse);
      expect(fixture.errors.whereType<LibrarySemanticFailure>(), isEmpty);
      expect(
        fixture.service.requests.every((request) => request.disposed),
        isTrue,
      );
    } finally {
      fixture.dispose();
    }
  });

  for (final filterChange in [false, true]) {
    testWidgets(
      "${filterChange ? 'filter' : 'folder'} change consumes the pending text search",
      (tester) async {
        final fixture = _Fixture();
        try {
          fixture.text.text = "fox";
          final target = filterChange
              ? fixture.query.copyWith(
                  metadataFilter: const LibraryMetadataFilter(
                    extensions: ["png"],
                  ),
                )
              : fixture.query.copyWith(rootId: "root-b");
          final search = filterChange
              ? fixture.search.changeFilters(target)
              : fixture.search.changeScope(target);
          await tester.pump();
          final request = fixture.service.requests.single;
          await tester.pump(const Duration(milliseconds: 300));
          expect(request.cancelled, isFalse);
          expect(fixture.service.requests, hasLength(1));
          request.result.complete(_results("changed-scope"));
          await search;
          expect(fixture.query.semanticResults?.id, "changed-scope");
          expect(fixture.query.rootId, target.rootId);
          expect(fixture.query.metadataFilter, target.metadataFilter);
        } finally {
          fixture.dispose();
        }
      },
    );
  }

  testWidgets("a disposed search cannot dismiss its successor's retry", (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifications = container.read(
      ameNotificationControllerProvider.notifier,
    );
    final publication = Completer<LibraryQueryUpdateOutcome>();
    final fixture = _Fixture(
      publication: publication.future,
      onFailure: LibrarySearchNotifications(notifications).setFailure,
    );
    fixture.text.text = "fox";
    final submission = fixture.search.submit();
    await tester.pump();
    fixture.service.requests.single.result.complete(_results("retiring"));
    await tester.pump();
    expect(fixture.query.semanticResults?.id, "retiring");
    fixture.dispose();
    LibrarySearchNotifications(
      notifications,
    ).setFailure(const LibrarySemanticFailure("semantic_model_unavailable"));
    final current = container.read(ameNotificationControllerProvider).current!;

    publication.complete(LibraryQueryUpdateOutcome.applied);
    await submission;
    expect(
      container.read(ameNotificationControllerProvider).current?.id,
      current.id,
    );
    expect(
      notifications.admitAction(current)?.actionId,
      LibrarySearchNotifications.retryAction,
    );
  });

  testWidgets("opening an album retires the previous search recovery", (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifications = container.read(
      ameNotificationControllerProvider.notifier,
    );
    final feedback = LibrarySearchNotifications(notifications);
    final fixture = _Fixture(onFailure: feedback.setFailure);
    addTearDown(fixture.dispose);
    fixture.text.text = "sunset";
    await tester.pump(const Duration(milliseconds: 250));
    const failure = LibrarySemanticFailure("semantic_model_unavailable");
    fixture.service.requests.single.result.completeError(failure);
    await tester.pump();
    final observed = container.read(ameNotificationControllerProvider).current!;
    expect(notifications.admitAction(observed), isNotNull);

    fixture.search.adopt(
      const LibraryGalleryQuery(collection: LibraryPeopleCollection()),
    );
    final after = container.read(ameNotificationControllerProvider);
    expect(after.current, isNull);
    expect(notifications.admitAction(observed), isNull);
    expect(after.history.single.technicalCode, failure.code);
    expect(after.history.single.detail, isNull);
  });

  testWidgets("previous result polling retires when a new search starts", (
    tester,
  ) async {
    final fixture = _Fixture();
    try {
      fixture.text.text = "fox";
      await tester.pump(const Duration(milliseconds: 250));
      fixture.service.requests.single.result.complete(_results("first"));
      await tester.pump();
      fixture.service.status = LibrarySemanticIndexStatus(
        indexing: false,
        featureGeneration: BigInt.two,
        budgetReached: false,
        blocked: true,
        issueCode: "model_unavailable",
      );

      fixture.text.text = "mountain";
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 3));
      expect(fixture.search.error, isNull);
      expect(fixture.search.hasUpdates, isFalse);
      expect(fixture.errors.whereType<LibrarySemanticIndexFailure>(), isEmpty);

      fixture.service.requests.last.result.complete(_results("second"));
      await tester.pump();
      expect(fixture.query.semanticResults?.id, "second");
      await tester.pump(const Duration(seconds: 3));
      expect(fixture.search.error, isA<LibrarySemanticIndexFailure>());
      expect(fixture.search.hasUpdates, isTrue);
    } finally {
      fixture.dispose();
    }
  });

  testWidgets(
    "committed input and explicit scope compose with remembered mode",
    (tester) async {
      final fixture = _Fixture();
      try {
        fixture.text.value = const TextEditingValue(
          text: "猫",
          composing: TextRange(start: 0, end: 1),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(fixture.service.requests, isEmpty);
        fixture.text.value = fixture.text.value.copyWith(
          composing: TextRange.empty,
        );
        final submission = fixture.search.submit();
        await tester.pump();
        expect(fixture.service.scopes.single.rootId, "root-a");
        fixture.service.requests.single.result.complete(_results("scoped"));
        await submission;
        expect(fixture.preservePosition, isFalse);
        final refinement = fixture.search.changeFilters(
          fixture.query.copyWith(
            metadataFilter: const LibraryMetadataFilter(extensions: ["png"]),
          ),
        );
        await tester.pump();
        fixture.service.requests.last.result.complete(_results("filtered"));
        await refinement;
        expect(fixture.preservePosition, isTrue);
        fixture.search.selectScope(true);
        await tester.pump();
        expect(fixture.service.scopes.last.rootId, isNull);
        expect(fixture.service.scopes.last.folderRelativePath, isNull);
        fixture.service.requests.last.result.complete(_results("library"));
        await tester.pump();
        fixture.search.selectMode(LibrarySearchMode.fileName);
        await tester.pump();
        expect(fixture.savedMode, LibrarySearchMode.fileName);
        expect(fixture.query.searchText, "猫");
        expect(fixture.query.semanticResults, isNull);
        await fixture.search.clear();
        expect(fixture.query.searchText, isEmpty);
        expect(fixture.query.rootId, isNull);
      } finally {
        fixture.dispose();
      }
    },
  );
}

Future<
  ({ProviderContainer container, _DelayedCatalog catalog, LibrarySearch search})
>
_mountWorkbench(WidgetTester tester, {_Service? service}) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final state = populatedScreenState(totalItems: 1);
  final catalog = _DelayedCatalog(
    LibrarySnapshot(
      catalogPath: state.catalogPath!,
      revision: state.catalogRevision!,
      queryId: state.queryId,
      roots: state.roots,
      assets: state.assets,
    ),
  );
  final container = ProviderContainer(
    overrides: applicationTestOverrides([
      initialLibraryStateProvider.overrideWithValue(state),
      libraryCatalogProvider.overrideWithValue(catalog),
      libraryOrganizationProvider.overrideWithValue(
        OrganizationServiceFixture(),
      ),
      libraryReviewProvider.overrideWithValue(ReviewServiceFixture()),
      librarySemanticSearchProvider.overrideWithValue(service),
      libraryScannerProvider.overrideWithValue(const NoopLibraryScanner()),
    ]),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AmeApp()),
  );
  await tester.pumpAndSettle();
  return (
    container: container,
    catalog: catalog,
    search: tester
        .widget<LibrarySearchBar>(find.byType(LibrarySearchBar))
        .discovery!,
  );
}

class _DelayedCatalog extends RecordingQueryCatalog {
  _DelayedCatalog(super.snapshot);
  Completer<void>? _held;

  Completer<void> holdNextRead() => _held = Completer<void>();

  @override
  Future<LibrarySnapshot> load({
    required int maxItems,
    required LibraryGalleryQuery query,
    LibraryCatalogCursor? after,
    LibraryCatalogCursor? before,
  }) async {
    final held = _held;
    _held = null;
    final result = await super.load(
      maxItems: maxItems,
      query: query,
      after: after,
      before: before,
    );
    if (held != null) await held.future;
    return result;
  }
}

LibrarySemanticResults _results(String id) => LibrarySemanticResults(
  id: id,
  catalogRevision: BigInt.one,
  featureGeneration: BigInt.one,
  eligibleItems: 1,
  indexedItems: 1,
  storageFull: false,
  items: const [],
);

class _Fixture {
  _Fixture({
    void Function(Object?)? onFailure,
    Future<LibraryQueryUpdateOutcome>? publication,
  }) {
    search = LibrarySearch(
      text: text,
      readQuery: () => query,
      publish: (value, {required preservePosition}) async {
        query = value;
        this.preservePosition = preservePosition;
        return publication ?? LibraryQueryUpdateOutcome.applied;
      },
      onFailure: (error) {
        errors.add(error);
        onFailure?.call(error);
      },
      supersedePublication: () {},
      allowContent: () => true,
      onModeChanged: (mode) => savedMode = mode,
      initialMode: LibrarySearchMode.content,
      service: service,
    );
  }
  final text = TextEditingController();
  final service = _Service();
  final errors = <Object?>[];
  LibraryGalleryQuery query = const LibraryGalleryQuery(
    rootId: "root-a",
    folderRelativePath: "animals",
  );
  LibrarySearchMode? savedMode;
  bool? preservePosition;
  late final LibrarySearch search;

  void dispose() {
    search.dispose();
    text.dispose();
  }
}

class _Service implements LibrarySemanticSearch {
  final requests = <_Request>[];
  final scopes = <LibraryGalleryQuery>[];
  Completer<void>? retryGate;
  Completer<void>? nextPreparation;
  LibrarySemanticIndexStatus? status;
  int retries = 0;
  @override
  Future<LibrarySemanticSearchRequest> prepare(
    LibraryGalleryQuery scope,
    LibrarySemanticInput input,
  ) async {
    scopes.add(scope);
    final preparation = nextPreparation;
    nextPreparation = null;
    await preparation?.future;
    for (final previous in requests) {
      previous.cancel();
    }
    final request = _Request();
    requests.add(request);
    return request;
  }

  @override
  Future<LibrarySemanticIndexStatus?> indexStatus() async => status;
  @override
  Future<void> retryIndex() async {
    retries += 1;
    await retryGate?.future;
  }
}

class _Request implements LibrarySemanticSearchRequest {
  final result = Completer<LibrarySemanticResults>();
  bool cancelled = false;
  bool disposed = false;
  @override
  Future<LibrarySemanticResults> run() async {
    final value = await result.future;
    if (cancelled) throw const LibrarySemanticFailure("semantic_cancelled");
    return value;
  }

  @override
  void cancel() => cancelled = true;
  @override
  void dispose() => disposed = true;
}
