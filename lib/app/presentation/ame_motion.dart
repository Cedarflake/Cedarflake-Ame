import "package:flutter/physics.dart";
import "package:material_ui/material_ui.dart";

enum AmeMotion {
  fastSpatial(Springs.standardFastSpatial),
  spatial(Springs.standardDefaultSpatial),
  expressiveFastSpatial(Springs.expressiveFastSpatial),
  expressiveSpatial(Springs.expressiveDefaultSpatial),
  fastEffects(Springs.standardFastEffects),
  effects(Springs.standardDefaultEffects),
  fadeThrough(Springs.standardDefaultEffects);

  const AmeMotion(this.spring);

  final SpringDescription spring;

  static bool reducedOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.reduceMotionOf(context);

  static bool disabledOf(BuildContext context) =>
      reducedOf(context) || !TickerMode.valuesOf(context).enabled;

  static ChipAnimationStyle chipStyleOf(BuildContext context) {
    final transition = reducedOf(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Durations.short3,
            reverseDuration: Durations.short2,
          );
    return ChipAnimationStyle(
      selectAnimation: transition,
      avatarDrawerAnimation: transition,
    );
  }

  bool get _allowsOvershoot =>
      this == expressiveFastSpatial || this == expressiveSpatial;

  SpringSimulation simulation(
    AnimationController controller, {
    required bool forward,
  }) => SpringSimulation(
    spring,
    controller.value,
    forward ? 1 : 0,
    controller.velocity,
    snapToEnd: true,
    tolerance: switch (this) {
      // Stop at subpixel travel on small glyphs.
      expressiveFastSpatial ||
      expressiveSpatial => const Tolerance(distance: 0.005, velocity: 0.15),
      // RenderAnimatedOpacity rounds to 8-bit alpha. Release the next result
      // when the outgoing result is invisible, even if the spring is coasting.
      fadeThrough => const Tolerance(distance: 0.5 / 255, velocity: 0.1),
      _ => Tolerance.defaultTolerance,
    },
  );

  void animate(AnimationController controller, {required bool forward}) {
    final target = forward ? 1.0 : 0.0;
    if (controller.value == target && !controller.isAnimating) return;
    final transition = simulation(controller, forward: forward);
    if (forward) {
      controller.animateWith(transition);
    } else {
      controller.animateBackWith(transition);
    }
  }
}

/// Only the current content participates in focus, semantics and actions.
class AmeContentResize extends StatefulWidget {
  const AmeContentResize({
    required this.child,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  State<AmeContentResize> createState() => _AmeContentResizeState();
}

class _AmeContentResizeState extends State<AmeContentResize> {
  final _content = GlobalKey();

  @override
  Widget build(BuildContext context) {
    // A zero-duration AnimatedSize can notify during layout. Bypass it without
    // losing an open tray's draft or keyboard focus when the preference changes.
    final child = KeyedSubtree(key: _content, child: widget.child);
    if (AmeMotion.disabledOf(context)) return child;
    return AnimatedSize(
      alignment: widget.alignment,
      curve: Easing.standard,
      duration: Durations.short4,
      child: child,
    );
  }
}

class AmeStateTransition extends StatefulWidget {
  const AmeStateTransition({
    required this.active,
    required this.motion,
    required this.builder,
    this.child,
    super.key,
  });

  final bool active;
  final AmeMotion motion;
  final Widget Function(BuildContext, Animation<double>, Widget?) builder;
  final Widget? child;

  @override
  State<AmeStateTransition> createState() => _AmeStateTransitionState();
}

class _AmeStateTransitionState extends State<AmeStateTransition>
    with TickerProviderStateMixin {
  late AnimationController _controller = _createController(
    widget.active ? 1 : 0,
  );

  AnimationController _createController(double value) {
    // Paint-only responses may travel past the target. Layout and alpha cannot.
    if (widget.motion._allowsOvershoot) {
      return AnimationController.unbounded(vsync: this, value: value);
    }
    return AnimationController(vsync: this, value: value.clamp(0.0, 1.0));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmeMotion.disabledOf(context)) {
      _controller.value = widget.active ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant AmeStateTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.motion._allowsOvershoot != widget.motion._allowsOvershoot) {
      final previous = _controller;
      _controller = _createController(previous.value);
      previous.dispose();
    }
    if (AmeMotion.disabledOf(context)) {
      _controller.value = widget.active ? 1 : 0;
    } else if (widget.active != oldWidget.active ||
        widget.motion != oldWidget.motion) {
      widget.motion.animate(_controller, forward: widget.active);
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _controller, widget.child);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
