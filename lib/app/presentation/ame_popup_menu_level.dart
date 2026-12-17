import "package:material_ui/material_ui.dart";

import "ame_popup_submenu.dart";

class AmePopupMenuLevel<T> {
  AmePopupMenuLevel({
    required this.depth,
    required this.items,
    required this.width,
    required this.animation,
    this.anchor,
    this.parentIndex = 0,
    this.controller,
    this.curve,
  }) : keys = [for (final _ in items) GlobalKey()],
       focusNodes = [
         for (final _ in items)
           FocusNode(skipTraversal: true, canRequestFocus: false),
       ];

  final int depth;
  final int parentIndex;
  final Rect? anchor;
  List<PopupMenuEntry<T>> items;
  double width;
  final Animation<double> animation;
  final AnimationController? controller;
  final CurvedAnimation? curve;
  final scope = FocusScopeNode();
  int? hoveredIndex;
  final List<GlobalKey> keys;
  final List<FocusNode> focusNodes;

  VoidCallback? _disconnect;

  void bind(
    AmeSubmenuSource<T> source,
    ValueChanged<AmeSubmenuPage<T>> publish,
  ) {
    _disconnect = source(publish);
  }

  void replace(AmeSubmenuPage<T> page) {
    items = page.items;
    width = page.width;
    hoveredIndex = null;
    while (keys.length > items.length) {
      keys.removeLast();
      focusNodes.removeLast().dispose();
    }
    while (keys.length < items.length) {
      keys.add(GlobalKey());
      focusNodes.add(FocusNode(skipTraversal: true, canRequestFocus: false));
    }
  }

  void stop() {
    _disconnect?.call();
    _disconnect = null;
  }

  void dispose() {
    stop();
    scope.dispose();
    for (final node in focusNodes) {
      node.dispose();
    }
    curve?.dispose();
    controller?.dispose();
  }
}
