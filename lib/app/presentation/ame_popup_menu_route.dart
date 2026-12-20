import "package:material_ui/material_ui.dart";

import "ame_menu_style.dart";
import "ame_popup_menu_tree.dart";

class AmePopupMenuRoute<T> extends PopupRoute<T> {
  AmePopupMenuRoute({
    required this.position,
    required this.width,
    required this.maximumHeight,
    required this.openAboveAnchor,
    required this.items,
    this.header,
    required this.initialValue,
    required this.capturedThemes,
    required this.barrierLabel,
    required this.reduceMotion,
  }) : super(
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
       );

  final RelativeRect position;
  final double width;
  final double? maximumHeight;
  final bool openAboveAnchor;
  final List<PopupMenuEntry<T>> items;
  final Widget? header;
  final T? initialValue;
  final CapturedThemes capturedThemes;
  final bool reduceMotion;

  CurvedAnimation? _motion;

  @override
  final String barrierLabel;

  @override
  bool get barrierDismissible => true;

  @override
  Color? get barrierColor => null;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : AmeMenuTransition.duration;

  @override
  Duration get reverseTransitionDuration => transitionDuration;

  @override
  Animation<double> createAnimation() => _motion ??= CurvedAnimation(
    parent: super.createAnimation(),
    curve: AmeMenuTransition.curve,
    reverseCurve: AmeMenuTransition.reverseCurve,
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => capturedThemes.wrap(
    AmePopupMenuTree<T>(
      position: position,
      width: width,
      maximumHeight: maximumHeight,
      openAboveAnchor: openAboveAnchor,
      items: items,
      header: header,
      initialValue: initialValue,
      animation: animation,
      reduceMotion: reduceMotion,
    ),
  );

  @override
  void dispose() {
    _motion?.dispose();
    super.dispose();
  }
}
