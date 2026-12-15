import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "ame_motion.dart";

class AmeExpansionIcon extends StatelessWidget {
  const AmeExpansionIcon({
    required this.expanded,
    this.icon = Symbols.arrow_drop_down_rounded,
    super.key,
  });

  final bool expanded;
  final IconData icon;

  @override
  Widget build(BuildContext context) => AmeStateTransition(
    active: expanded,
    motion: AmeMotion.expressiveSpatial,
    child: Icon(icon),
    builder: (context, progress, child) => RotationTransition(
      turns: progress.drive(Tween<double>(begin: 0, end: 0.5)),
      child: child,
    ),
  );
}

/// Keep the font variations fixed while the glyph changes under a stable target.
class AmeSelectionIcon extends StatelessWidget {
  const AmeSelectionIcon({
    required this.icon,
    required this.selected,
    required this.size,
    this.semanticLabel,
    super.key,
  });

  final IconData icon;
  final bool selected;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final outline = Icon(icon, size: size, opticalSize: size, fill: 0);
    final filled = Icon(icon, size: size, opticalSize: size, fill: 1);
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: AmeStateTransition(
        active: selected,
        motion: AmeMotion.expressiveFastSpatial,
        builder: (context, progress, _) => AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final t = progress.value;
            final fill = t.clamp(0.0, 1.0);
            return Transform.scale(
              scale: 1 + (t - fill),
              transformHitTests: false,
              child: switch (fill) {
                0 => outline,
                1 => filled,
                _ => Stack(
                  alignment: Alignment.center,
                  children: [
                    outline,
                    Opacity(opacity: fill, child: filled),
                  ],
                ),
              },
            );
          },
        ),
      ),
    );
  }
}

class AmeSelectionMark extends StatelessWidget {
  const AmeSelectionMark({
    required this.visible,
    required this.child,
    super.key,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AmeStateTransition(
      active: visible,
      motion: AmeMotion.expressiveFastSpatial,
      child: child,
      builder: (context, progress, child) => AnimatedBuilder(
        animation: progress,
        child: child,
        builder: (context, child) => progress.value <= 0
            ? const SizedBox.shrink()
            : Transform.scale(
                scale: progress.value,
                transformHitTests: false,
                child: child,
              ),
      ),
    ),
  );
}

class AmeCrossFadeIcon extends StatelessWidget {
  const AmeCrossFadeIcon({
    required this.active,
    required this.inactiveIcon,
    required this.activeIcon,
    super.key,
  });

  final bool active;
  final IconData inactiveIcon;
  final IconData activeIcon;

  @override
  Widget build(BuildContext context) => AmeStateTransition(
    active: active,
    motion: AmeMotion.fastEffects,
    builder: (context, progress, _) => Stack(
      alignment: Alignment.center,
      children: [
        FadeTransition(
          opacity: ReverseAnimation(progress),
          child: Icon(inactiveIcon),
        ),
        FadeTransition(opacity: progress, child: Icon(activeIcon)),
      ],
    ),
  );
}
