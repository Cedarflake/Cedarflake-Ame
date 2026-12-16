import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "ame_flip_transition.dart";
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

/// Only the size responds to the spring. Overlapping glyphs fill each other's cutouts.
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
  Widget build(BuildContext context) => AmeStateTransition(
    active: selected,
    motion: AmeMotion.expressiveFastSpatial,
    child: Icon(
      icon,
      size: size,
      opticalSize: size,
      fill: selected ? 1 : 0,
      semanticLabel: semanticLabel,
    ),
    builder: (context, progress, child) => AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final t = progress.value;
        final rebound = t - t.clamp(0.0, 1.0);
        return Transform.scale(
          scale: 1 + rebound,
          transformHitTests: false,
          child: child,
        );
      },
    ),
  );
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

/// A passive folder or album icon. The enclosing control owns focus and selection.
class AmeSelectionFlip extends StatelessWidget {
  const AmeSelectionFlip({
    required this.icon,
    required this.selected,
    super.key,
  });

  final Widget icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 24,
      child: AmeFlipTransition(
        showBack: selected,
        front: IconTheme.merge(
          data: const IconThemeData(size: 24),
          child: icon,
        ),
        back: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primary,
            shape: BoxShape.circle,
          ),
          child: Icon(Symbols.check_rounded, size: 18, color: colors.onPrimary),
        ),
      ),
    );
  }
}
