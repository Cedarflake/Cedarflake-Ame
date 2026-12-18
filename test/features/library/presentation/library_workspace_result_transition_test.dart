import "package:cedarflake_ame/features/library/application/library_workbench_controller.dart";
import "package:cedarflake_ame/features/library/domain/library_models.dart";
import "package:cedarflake_ame/features/library/presentation/coordination/library_workspace_result_handoff.dart";
import "package:cedarflake_ame/features/library/presentation/widgets/library_workspace_result_transition.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("album changes defer only the latest position until exit", (
    tester,
  ) async {
    final positions = <int>[];
    final handoff = LibraryWorkspaceResultHandoff(
      onPublished: (value) => positions.add(value.generation),
    );
    addTearDown(handoff.dispose);
    const album = LibraryGalleryCollection.album("trips");
    const favorites = LibraryGalleryCollection.favorites();
    const smart = LibraryGalleryCollection.smartAlbum(categoryId: "outdoors");
    late Animation<double> opacity;
    Future<void> show(LibraryGalleryCollection collection) => tester.pumpWidget(
      MaterialApp(
        home: LibraryWorkspaceResultTransition(
          destination: LibraryWorkspace.albums,
          handoff: handoff,
          hasResults: true,
          builder: (_, progress) {
            opacity = progress;
            return SizedBox(key: ValueKey(collection));
          },
        ),
      ),
    );
    await show(album);
    handoff.begin();
    handoff.publish((generation: 1, position: null, preservePosition: false));
    await show(favorites);
    await tester.pump(const Duration(milliseconds: 40));
    expect(opacity.value, inExclusiveRange(0, 1));
    expect(find.byKey(const ValueKey(album)), findsOneWidget);
    handoff.begin();
    handoff.publish((generation: 2, position: null, preservePosition: false));
    await show(smart);
    expect(positions, isEmpty);
    await tester.pumpAndSettle();
    expect(positions, [2]);
    expect(find.byKey(const ValueKey(smart)), findsOneWidget);
    expect(opacity.value, 1);
    expect(
      libraryWorkspacePresentation(
        LibraryWorkspace.albums,
        const LibraryGalleryQuery(collection: smart),
      ),
      libraryWorkspacePresentation(
        LibraryWorkspace.albums,
        const LibraryGalleryQuery(
          collection: LibraryGalleryCollection.smartAlbum(
            categoryId: "outdoors",
            review: LibraryClassificationReviewFilter.pending,
          ),
        ),
      ),
    );
  });

  testWidgets(
    "workspace results finish their exit before showing the latest publication",
    (tester) async {
      var destination = LibraryWorkspace.gallery;
      var hasResults = true;
      var reducedMotion = false;
      var count = 63000;
      var year = 2025;
      var activations = 0;
      var layoutFeedback = 0;
      var renderedOpacity = 0.0;
      late Animation<double> opacity;
      final childKey = GlobalKey();
      final scroll = ScrollController();
      final publishedPositions = <int>[];
      final handoff = LibraryWorkspaceResultHandoff(
        onPublished: (publication) {
          publishedPositions.add(publication.generation);
          if (scroll.hasClients) scroll.jumpTo(0);
        },
      );
      final layoutChanges = ValueNotifier(0);
      addTearDown(scroll.dispose);
      addTearDown(handoff.dispose);
      addTearDown(layoutChanges.dispose);

      Future<void> render() => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reducedMotion),
            child: LibraryWorkspaceResultTransition(
              destination: destination,
              hasResults: hasResults,
              handoff: handoff,
              builder: (context, animation) {
                opacity = animation;
                renderedOpacity = animation.value;
                return Material(
                  child: Column(
                    children: [
                      Visibility(
                        visible: hasResults,
                        maintainSize: true,
                        maintainState: true,
                        maintainAnimation: true,
                        child: FadeTransition(
                          opacity: animation,
                          child: Text('$count', key: const Key('count')),
                        ),
                      ),
                      Expanded(
                        child: hasResults
                            ? FadeTransition(
                                opacity: animation,
                                child: ListView(
                                  controller: scroll,
                                  padding: const EdgeInsets.only(top: 200),
                                  children: [
                                    _ActiveLayoutFeedback(
                                      layoutChanges: layoutChanges,
                                      onFeedback: () => layoutFeedback += 1,
                                    ),
                                    Text('$year', key: const Key('timeline')),
                                    TextField(key: childKey),
                                    TextButton(
                                      key: const Key('activate'),
                                      onPressed: () => activations += 1,
                                      child: const Text('Open'),
                                    ),
                                    const SizedBox(height: 900),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      await render();
      final retained = childKey.currentState;
      expect(opacity.value, 1);
      await render();
      expect(childKey.currentState, same(retained));
      expect(layoutFeedback, greaterThan(0));
      final feedbackBeforeExit = layoutFeedback;
      scroll.jumpTo(80);
      handoff.begin();
      destination = LibraryWorkspace.albums;
      hasResults = false;
      await render();
      expect(opacity.value, 1);
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '63000');
      expect(
        tester.widget<Text>(find.byKey(const Key('timeline'))).data,
        '2025',
      );
      expect(scroll.positions, hasLength(1));
      await tester.tap(find.byKey(const Key('activate')), warnIfMissed: false);
      expect(activations, 0);
      handoff.publish((generation: 1, position: null, preservePosition: false));
      handoff.publish((generation: 2, position: null, preservePosition: false));
      expect(publishedPositions, isEmpty);
      expect(scroll.offset, 80);
      layoutChanges.value += 1;
      await tester.pump(const Duration(milliseconds: 40));
      expect(layoutFeedback, feedbackBeforeExit);
      expect(opacity.value, greaterThan(0));
      expect(opacity.value, lessThan(1));
      expect(childKey.currentState, same(retained));
      expect(scroll.offset, 80);
      await tester.pumpAndSettle();
      expect(publishedPositions, [2]);
      expect(opacity.value, 0);
      expect(find.byKey(const Key('timeline')), findsNothing);
      expect(scroll.positions, isEmpty);
      count = 12;
      year = 2026;
      hasResults = true;
      final feedbackBeforeEntry = layoutFeedback;
      await render();
      expect(layoutFeedback, greaterThan(feedbackBeforeEntry));
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '12');
      expect(
        tester.widget<Text>(find.byKey(const Key('timeline'))).data,
        '2026',
      );
      expect(opacity.value, 0);
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity.value, 0);
      await tester.pump();
      await tester.pump();
      expect(opacity.value, 0);
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity.value, greaterThan(0));
      expect(opacity.value, lessThan(1));
      await tester.pumpAndSettle();
      await render();
      expect(opacity.value, 1);
      final albumChild = childKey.currentState;
      expect(scroll.positions, hasLength(1));
      await tester.tap(find.byKey(const Key('activate')));
      expect(activations, 1);

      destination = LibraryWorkspace.gallery;
      count = 63000;
      year = 2025;
      await render();
      await tester.pump(const Duration(milliseconds: 40));
      final interruptedOpacity = opacity.value;
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '12');
      destination = LibraryWorkspace.albums;
      count = 24;
      await render();
      expect(opacity.value, interruptedOpacity);
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '12');
      await tester.pumpAndSettle();
      expect(opacity.value, 1);
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '24');
      expect(childKey.currentState, same(albumChild));
      expect(scroll.positions, hasLength(1));

      scroll.jumpTo(80);
      handoff.begin();
      destination = LibraryWorkspace.gallery;
      await render();
      handoff.publish((generation: 3, position: null, preservePosition: false));
      reducedMotion = true;
      await render();
      expect(renderedOpacity, 0);
      expect(publishedPositions, [2, 3]);
      expect(scroll.offset, 0);
      expect(opacity.value, 1);
      hasResults = false;
      await render();
      expect(opacity.value, 0);
      expect(find.byKey(const Key('timeline')), findsNothing);
      hasResults = true;
      count = 63000;
      await render();
      expect(opacity.value, 1);
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '63000');
      expect(scroll.positions, hasLength(1));

      reducedMotion = false;
      destination = LibraryWorkspace.albums;
      hasResults = false;
      await render();
      await tester.pumpAndSettle();
      hasResults = true;
      await render();
      hasResults = false;
      await render();
      await tester.pumpAndSettle();
      expect(opacity.value, 0);
      expect(find.byKey(const Key('timeline')), findsNothing);
      hasResults = true;
      await render();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

class _ActiveLayoutFeedback extends StatelessWidget {
  const _ActiveLayoutFeedback({
    required this.layoutChanges,
    required this.onFeedback,
  });

  final Listenable layoutChanges;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: layoutChanges,
    builder: (context, child) {
      final isActive = TickerMode.valuesOf(context).enabled;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            isActive &&
            TickerMode.getValuesNotifier(context).value.enabled) {
          onFeedback();
        }
      });
      return const SizedBox.shrink();
    },
  );
}
