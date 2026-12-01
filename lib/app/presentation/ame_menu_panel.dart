import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "ame_menu.dart";

class AmeMenuPanel extends StatelessWidget {
  const AmeMenuPanel({
    required this.anchor,
    required this.isSubmenu,
    required this.width,
    required this.animation,
    required this.onDismiss,
    required this.child,
    super.key,
  });

  final RawMenuOverlayInfo anchor;
  final bool isSubmenu;
  final double width;
  final Animation<double> animation;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = PopupMenuTheme.of(context);
    return CustomSingleChildLayout(
      delegate: _MenuPanelLayout(
        anchor: anchor.anchorRect,
        isSubmenu: isSubmenu,
        direction: Directionality.of(context),
      ),
      child: SizedBox(
        width: width,
        child: TapRegion(
          groupId: anchor.tapRegionGroupId,
          onTapOutside: (_) => onDismiss(),
          child: AnimatedBuilder(
            animation: animation,
            child: Material(
              color: theme.color,
              elevation: theme.elevation ?? AmeMenuMetrics.elevation,
              shadowColor: theme.shadowColor,
              surfaceTintColor: theme.surfaceTintColor,
              shape: theme.shape ?? AmeMenuMetrics.shape,
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: AmeMenuMetrics.menuPadding,
                child: child,
              ),
            ),
            builder: (context, child) => FadeTransition(
              opacity: animation,
              child: ClipRect(
                clipBehavior: animation.value == 1 ? Clip.none : Clip.hardEdge,
                clipper: _MenuRevealClipper(progress: animation.value),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuPanelLayout extends SingleChildLayoutDelegate {
  const _MenuPanelLayout({
    required this.anchor,
    required this.isSubmenu,
    required this.direction,
  });

  final Rect anchor;
  final bool isSubmenu;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    const padding = AmeMenuMetrics.viewportPadding * 2;
    return BoxConstraints(
      maxWidth: math.max(0, constraints.maxWidth - padding),
      maxHeight: math.max(0, constraints.maxHeight - padding),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const edge = AmeMenuMetrics.viewportPadding;
    const gap = 4.0;
    final right = size.width - edge - childSize.width;
    final bottom = size.height - edge - childSize.height;
    double x;
    double y;
    if (isSubmenu) {
      final opensRight = direction == TextDirection.ltr;
      x = opensRight ? anchor.right : anchor.left - childSize.width;
      if (x > right) x = anchor.left - childSize.width;
      if (x < edge) x = anchor.right;
      y = anchor.bottom + AmeMenuMetrics.verticalPadding - childSize.height;
    } else {
      x = direction == TextDirection.ltr
          ? anchor.right - childSize.width
          : anchor.left;
      y = anchor.top - gap - childSize.height;
    }
    return Offset(
      x.clamp(edge, math.max(edge, right)),
      y.clamp(edge, math.max(edge, bottom)),
    );
  }

  @override
  bool shouldRelayout(_MenuPanelLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      isSubmenu != oldDelegate.isSubmenu ||
      direction != oldDelegate.direction;
}

class _MenuRevealClipper extends CustomClipper<Rect> {
  const _MenuRevealClipper({required this.progress});
  final double progress;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(
    0,
    size.height * (1 - progress),
    size.width,
    size.height * progress,
  );

  @override
  bool shouldReclip(_MenuRevealClipper oldClipper) =>
      progress != oldClipper.progress;
}
