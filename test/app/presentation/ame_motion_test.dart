import "package:cedarflake_ame/app/presentation/ame_choice.dart";
import "package:cedarflake_ame/app/presentation/ame_motion.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_test/flutter_test.dart";

import "../../support/localized_test_app.dart";

void main() {
  testWidgets("changing a choice retains its closing arrow transition", (
    tester,
  ) async {
    for (final menu in [false, true]) {
      final selected = ValueNotifier(1);
      const entries = [
        AmeChoiceEntry(value: 1, label: "One"),
        AmeChoiceEntry(value: 2, label: "Two"),
      ];
      await tester.pumpWidget(
        LocalizedTestApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: selected,
              builder: (context, value, _) => menu
                  ? AmeChoice<int>.menu(
                      value: value,
                      entries: entries,
                      onSelected: (value) => selected.value = value!,
                    )
                  : AmeChoice<int>(
                      value: value,
                      entries: entries,
                      onSelected: (value) => selected.value = value!,
                    ),
            ),
          ),
        ),
      );
      await tester.tap(find.text("One"));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("ame-choice-option-2")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(selected.value, 2);
      final arrow = find.descendant(
        of: find.byType(AmeChoice<int>),
        matching: find.byType(RotationTransition),
      );
      expect(
        tester.widget<RotationTransition>(arrow).turns.value,
        inExclusiveRange(0, 0.5),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<RotationTransition>(arrow).turns.value, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      selected.dispose();
    }
  });

  testWidgets("disabling resize mid-edit keeps the draft and focus", (
    tester,
  ) async {
    Future<void> show(double height, {bool reduced = false}) =>
        tester.pumpWidget(
          LocalizedTestApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: Align(
                  child: AmeContentResize(
                    child: SizedBox(
                      height: height,
                      child: const TextField(autofocus: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    await show(100);
    await tester.enterText(find.byType(TextField), "Trip");
    await show(200);
    await tester.pump(const Duration(milliseconds: 32));
    await show(200, reduced: true);
    await show(120, reduced: true);
    await tester.pump();
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.controller.text, "Trip");
    expect(field.focusNode.hasFocus, isTrue);
    expect(tester.getSize(find.byType(AmeContentResize)).height, 120);
    expect(tester.takeException(), isNull);
  });

  testWidgets("reversal retains velocity and retires at the exact endpoint", (
    tester,
  ) async {
    for (final motion in AmeMotion.values) {
      final controller = AnimationController(vsync: tester);
      motion.animate(controller, forward: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final value = controller.value;
      final velocity = controller.velocity;
      expect(value, inExclusiveRange(0, 1));
      expect(velocity, greaterThan(0));

      motion.animate(controller, forward: false);
      expect(controller.value, value);
      expect(controller.velocity, closeTo(velocity, 0.0001));
      await tester.pumpAndSettle();
      expect(controller.value, 0);
      expect(controller.status, AnimationStatus.dismissed);
      expect(controller.isAnimating, isFalse);

      motion.animate(controller, forward: true);
      await tester.pumpAndSettle();
      expect(controller.value, 1);
      expect(controller.status, AnimationStatus.completed);
      controller.dispose();
    }
  });

  testWidgets(
    "spatial response can reverse during overshoot without clipping opacity",
    (tester) async {
      var active = false;
      var reduced = false;
      late Animation<double> spatial;
      late Animation<double> opacity;
      Future<void> show() => tester.pumpWidget(
        LocalizedTestApp(
          home: MediaQuery(
            data: MediaQueryData(reduceMotion: reduced),
            child: AmeStateTransition(
              active: active,
              motion: AmeMotion.expressiveFastSpatial,
              builder: (context, progress, _) {
                spatial = progress;
                return AmeStateTransition(
                  active: active,
                  motion: AmeMotion.fastEffects,
                  builder: (context, progress, _) {
                    opacity = progress;
                    return FadeTransition(opacity: progress);
                  },
                );
              },
            ),
          ),
        ),
      );
      await show();
      active = true;
      await show();
      for (var i = 0; i < 20 && spatial.value <= 1; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(opacity.value, inInclusiveRange(0, 1));
      }
      final turn = spatial.value;
      expect(turn, greaterThan(1));
      active = false;
      await show();
      expect(spatial.value, turn);
      await tester.pump(const Duration(milliseconds: 32));
      reduced = true;
      await show();
      expect(spatial.value, 0);
      expect(opacity.value, 0);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    "reduced motion and inactive surfaces finish an interrupted state",
    (tester) async {
      var active = false;
      var reducedMotion = false;
      var enabled = true;
      late StateSetter update;
      late Animation<double> animation;
      await tester.pumpWidget(
        LocalizedTestApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MediaQuery(
                data: MediaQueryData(disableAnimations: reducedMotion),
                child: TickerMode(
                  enabled: enabled,
                  child: AmeStateTransition(
                    active: active,
                    motion: AmeMotion.fastSpatial,
                    builder: (context, progress, _) {
                      animation = progress;
                      return RotationTransition(
                        turns: progress,
                        child: const Icon(Icons.arrow_downward),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      );
      expect(animation.value, 0);
      update(() => active = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(animation.value, inExclusiveRange(0, 1));
      update(() => reducedMotion = true);
      await tester.pump();
      expect(animation.value, 1);
      expect(tester.binding.transientCallbackCount, 0);

      update(() {
        reducedMotion = false;
        active = false;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(animation.value, inExclusiveRange(0, 1));
      update(() => enabled = false);
      await tester.pump();
      expect(animation.value, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
