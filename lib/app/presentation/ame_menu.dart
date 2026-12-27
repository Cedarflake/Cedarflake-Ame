import "dart:async";

import "package:material_ui/material_ui.dart";

import "ame_motion.dart";
import "ame_menu_style.dart";
import "ame_popup_menu_position.dart";
import "ame_popup_menu_route.dart";
import "ame_popup_menu_surface.dart";

export "ame_menu_style.dart";
export "ame_popup_submenu.dart";

typedef AmePopupMenuButtonBuilder =
    Widget Function(BuildContext context, VoidCallback openMenu);

class AmePopupMenuButton<T> extends StatefulWidget {
  const AmePopupMenuButton({
    required this.labels,
    required this.items,
    required this.onSelected,
    required this.builder,
    this.shortcuts = const [],
    this.menuWidth,
    this.header,
    this.maximumHeight,
    this.hasContentIcon = true,
    this.leadingIconWidth = 0,
    this.verticalGap = 4,
    this.openAboveAnchor = false,
    this.viewportRightMargin,
    this.onOpened,
    this.onOpenChanged,
    this.initialValue,
    super.key,
  });

  final Iterable<String> labels;
  final Iterable<String> shortcuts;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;
  final AmePopupMenuButtonBuilder builder;
  final double? menuWidth;
  final PreferredSizeWidget? header;
  final double? maximumHeight;
  final bool hasContentIcon;
  final double leadingIconWidth;
  final double verticalGap;
  final bool openAboveAnchor;
  final double? viewportRightMargin;
  final VoidCallback? onOpened;
  final ValueChanged<bool>? onOpenChanged;
  final T? initialValue;

  @override
  State<AmePopupMenuButton<T>> createState() => _AmePopupMenuButtonState<T>();
}

class _AmePopupMenuButtonState<T> extends State<AmePopupMenuButton<T>> {
  final GlobalKey _anchorKey = GlobalKey(debugLabel: "Ame popup menu anchor");
  bool _isRouteOpen = false;

  @override
  Widget build(BuildContext context) {
    final anchor = SizedBox(
      key: _anchorKey,
      child: Builder(
        builder: (context) =>
            widget.builder(context, () => _requestOpen(context)),
      ),
    );
    if (!widget.openAboveAnchor) return anchor;
    return AmePopupMenuSurface(child: anchor);
  }

  void _requestOpen(BuildContext menuContext) {
    if (!_isRouteOpen) {
      unawaited(_openMenu(menuContext));
    }
  }

  ({RelativeRect position, double maximumHeight})? _aboveAnchorPosition(
    double menuWidth,
  ) {
    final anchorContext = _anchorKey.currentContext;
    if (anchorContext == null) return null;
    return amePopupMenuAboveAnchor(
      context: context,
      anchorContext: anchorContext,
      menuWidth: menuWidth,
      menuHeight: widget.items.fold<double>(
        AmeMenuMetrics.menuPadding.vertical +
            (widget.header?.preferredSize.height ?? 0),
        (height, item) => height + item.height,
      ),
      verticalGap: widget.verticalGap,
      viewportRightMargin: widget.viewportRightMargin,
    );
  }

  Future<void> _openMenu(BuildContext menuContext) async {
    final anchorContext = _anchorKey.currentContext;
    if (anchorContext == null) {
      return;
    }
    final menuWidth =
        widget.menuWidth ??
        amePopupMenuContentWidth(
          context: menuContext,
          labels: widget.labels,
          shortcuts: widget.shortcuts,
          hasContentIcon: widget.hasContentIcon,
          leadingIconWidth: widget.leadingIconWidth,
        );
    final above = widget.openAboveAnchor
        ? _aboveAnchorPosition(menuWidth)
        : null;
    if (widget.openAboveAnchor && above == null) return;
    final position =
        above?.position ??
        amePopupMenuBelowAnchor(
          context: context,
          anchorContext: anchorContext,
          verticalGap: widget.verticalGap,
          viewportRightMargin: widget.viewportRightMargin,
        );
    if (position == null) {
      return;
    }
    _isRouteOpen = true;
    try {
      widget.onOpenChanged?.call(true);
      widget.onOpened?.call();
      final selected = await showAmePopupMenu<T>(
        context: menuContext,
        position: position,
        labels: widget.labels,
        shortcuts: widget.shortcuts,
        items: widget.items,
        header: widget.header,
        menuWidth: menuWidth,
        hasContentIcon: widget.hasContentIcon,
        maximumHeight: above == null
            ? widget.maximumHeight
            : (widget.maximumHeight ?? above.maximumHeight)
                  .clamp(0.0, above.maximumHeight)
                  .toDouble(),
        leadingIconWidth: widget.leadingIconWidth,
        initialValue: widget.initialValue,
      );
      if (mounted && selected != null) {
        widget.onSelected(selected);
      }
    } finally {
      _isRouteOpen = false;
      if (mounted) {
        widget.onOpenChanged?.call(false);
      }
    }
  }
}

Future<T?> showAmePopupMenu<T>({
  required BuildContext context,
  required RelativeRect position,
  required Iterable<String> labels,
  Iterable<String> shortcuts = const [],
  required List<PopupMenuEntry<T>> items,
  double? menuWidth,
  PreferredSizeWidget? header,
  double? maximumHeight,
  bool hasContentIcon = true,
  double leadingIconWidth = 0,
  T? initialValue,
}) {
  final resolvedWidth =
      menuWidth ??
      amePopupMenuContentWidth(
        context: context,
        labels: labels,
        shortcuts: shortcuts,
        hasContentIcon: hasContentIcon,
        leadingIconWidth: leadingIconWidth,
      );
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<T>(
    AmePopupMenuRoute<T>(
      position: position,
      width: resolvedWidth,
      maximumHeight: maximumHeight,
      openAboveAnchor: AmePopupMenuSurface.maybeOf(context) != null,
      initialValue: initialValue,
      items: items,
      header: header,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      reduceMotion: AmeMotion.reducedOf(context),
    ),
  );
}
