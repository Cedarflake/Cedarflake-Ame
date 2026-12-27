import "dart:math" as math;
import "dart:ui" show SemanticsRole;

import "package:material_ui/material_ui.dart";

import "ame_menu_style.dart";
import "ame_scroll_motion.dart";
import "ame_scroll_motion_theme.dart";

class AmePopupMenuPanel extends StatelessWidget {
  const AmePopupMenuPanel({
    required this.position,
    this.submenuAnchor,
    required this.width,
    this.maximumHeight,
    required this.openAboveAnchor,
    required this.animation,
    required this.itemCount,
    this.header,
    required this.child,
    super.key,
  }) : assert(width >= 0),
       assert(maximumHeight == null || maximumHeight >= 0),
       assert(itemCount > 0),
       assert(
         !openAboveAnchor || submenuAnchor != null || maximumHeight != null,
       );

  final RelativeRect position;
  final Rect? submenuAnchor;
  final double width;
  final double? maximumHeight;
  final bool openAboveAnchor;
  final Animation<double> animation;
  final int itemCount;
  final Widget? header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = PopupMenuTheme.of(context);
    final colors = Theme.of(context).colorScheme;
    final direction = Directionality.of(context);
    final safePadding = MediaQuery.paddingOf(context);
    final padding = (theme.menuPadding ?? AmeMenuMetrics.menuPadding).resolve(
      direction,
    );
    final heading = header;
    Widget scroll = SingleChildScrollView(
      padding: heading == null ? padding : padding.copyWith(top: 0),
      child: child,
    );
    if (context.dependOnInheritedWidgetOfExactType<AmeScrollMotionTheme>() !=
        null) {
      scroll = AmeScrollMotion(child: scroll);
    }

    final content = heading == null
        ? scroll
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: padding.copyWith(bottom: 0), child: heading),
              Flexible(child: scroll),
            ],
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        const inset = AmeMenuMetrics.viewportPadding;
        final viewport = Rect.fromLTWH(
          safePadding.left + inset,
          safePadding.top + inset,
          math.max(
            0,
            constraints.maxWidth - safePadding.horizontal - inset * 2,
          ),
          math.max(0, constraints.maxHeight - safePadding.vertical - inset * 2),
        );
        final panelWidth = math.min(width, viewport.width);
        final anchor = submenuAnchor;
        bool growsLeft;
        double left;
        if (anchor != null) {
          final roomOnLeft = anchor.left - viewport.left;
          final roomOnRight = viewport.right - anchor.right;
          growsLeft = direction == TextDirection.rtl;
          final preferredRoom = growsLeft ? roomOnLeft : roomOnRight;
          final otherRoom = growsLeft ? roomOnRight : roomOnLeft;
          if (preferredRoom < panelWidth && otherRoom > preferredRoom) {
            growsLeft = !growsLeft;
          }
          left = growsLeft ? anchor.left - panelWidth : anchor.right;
        } else {
          growsLeft =
              position.left > position.right ||
              (position.left == position.right &&
                  direction == TextDirection.rtl);
          left = growsLeft
              ? constraints.maxWidth - position.right - panelWidth
              : position.left;
        }
        left = left.clamp(viewport.left, viewport.right - panelWidth);

        var verticalEdge = position.top;
        if (anchor != null) {
          verticalEdge = openAboveAnchor
              ? anchor.bottom + AmeMenuMetrics.verticalPadding
              : anchor.top - AmeMenuMetrics.verticalPadding;
        } else if (openAboveAnchor) {
          verticalEdge += maximumHeight!;
        }
        verticalEdge = verticalEdge.clamp(viewport.top, viewport.bottom);
        final availableHeight = openAboveAnchor
            ? verticalEdge - viewport.top
            : viewport.height;
        final panelHeight = math.min(
          maximumHeight ?? double.infinity,
          availableHeight,
        );
        final horizontalOrigin = openAboveAnchor && anchor == null
            ? 0.0
            : (growsLeft ? 1.0 : -1.0);
        final alignment = Alignment(horizontalOrigin, openAboveAnchor ? 1 : -1);
        final phase = 1 / (itemCount + 1.5);

        return AnimatedBuilder(
          animation: animation,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: panelWidth,
              maxWidth: panelWidth,
              maxHeight: panelHeight,
            ),
            child: Semantics(
              role: SemanticsRole.menu,
              explicitChildNodes: true,
              child: content,
            ),
          ),
          builder: (context, content) {
            final progress = animation.value.clamp(0.0, 1.0);
            return CustomSingleChildLayout(
              delegate: _PopupPanelLayout(
                viewport: viewport,
                left: left,
                verticalEdge: verticalEdge,
                width: panelWidth,
                maximumHeight: panelHeight,
                horizontalOrigin: horizontalOrigin,
                openAboveAnchor: openAboveAnchor,
              ),
              child: Opacity(
                opacity: const Interval(0, 1 / 3).transform(progress),
                alwaysIncludeSemantics: true,
                child: Material(
                  type: MaterialType.card,
                  color: theme.color ?? colors.surfaceContainer,
                  elevation: theme.elevation ?? AmeMenuMetrics.elevation,
                  shadowColor: theme.shadowColor ?? colors.shadow,
                  surfaceTintColor:
                      theme.surfaceTintColor ?? Colors.transparent,
                  shape: theme.shape ?? AmeMenuMetrics.shape,
                  clipBehavior: Clip.antiAlias,
                  child: Align(
                    alignment: alignment,
                    widthFactor: Interval(0, phase).transform(progress),
                    heightFactor: Interval(
                      0,
                      phase * itemCount,
                    ).transform(progress),
                    child: content,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _PopupPanelLayout extends SingleChildLayoutDelegate {
  const _PopupPanelLayout({
    required this.viewport,
    required this.left,
    required this.verticalEdge,
    required this.width,
    required this.maximumHeight,
    required this.horizontalOrigin,
    required this.openAboveAnchor,
  });

  final Rect viewport;
  final double left;
  final double verticalEdge;
  final double width;
  final double maximumHeight;
  final double horizontalOrigin;
  final bool openAboveAnchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: width, maxHeight: maximumHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = left + (width - childSize.width) * (horizontalOrigin + 1) / 2;
    final y = openAboveAnchor
        ? verticalEdge - childSize.height
        : verticalEdge.clamp(viewport.top, viewport.bottom - childSize.height);
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PopupPanelLayout oldDelegate) =>
      viewport != oldDelegate.viewport ||
      left != oldDelegate.left ||
      verticalEdge != oldDelegate.verticalEdge ||
      width != oldDelegate.width ||
      maximumHeight != oldDelegate.maximumHeight ||
      horizontalOrigin != oldDelegate.horizontalOrigin ||
      openAboveAnchor != oldDelegate.openAboveAnchor;
}
