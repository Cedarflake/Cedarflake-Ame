import "dart:ui" show SemanticsRole;

import "package:material_ui/material_ui.dart";

import "ame_menu_style.dart";

class AmePopupSubmenuItem<T> extends PopupMenuItem<T> {
  const AmePopupSubmenuItem({
    required this.items,
    required this.labels,
    required super.child,
    this.shortcuts = const [],
    this.menuWidth,
    this.hasContentIcon = true,
    this.leadingIconWidth = 0,
    super.enabled,
    super.key,
  });

  final List<PopupMenuEntry<T>> items;
  final Iterable<String> labels;
  final Iterable<String> shortcuts;
  final double? menuWidth;
  final bool hasContentIcon;
  final double leadingIconWidth;

  @override
  PopupMenuItemState<T, AmePopupSubmenuItem<T>> createState() =>
      _AmePopupSubmenuItemState<T>();
}

class _AmePopupSubmenuItemState<T>
    extends PopupMenuItemState<T, AmePopupSubmenuItem<T>> {
  @override
  void handleTap() => AmePopupSubmenuScope.of(context).open();

  @override
  Widget buildChild() => Row(
    children: [
      Expanded(child: widget.child!),
      const SizedBox(width: AmeMenuMetrics.iconLabelGap),
      const Icon(Icons.chevron_right, size: AmeMenuMetrics.iconSize),
    ],
  );

  @override
  Widget buildSemantics({required Widget child}) => Semantics(
    role: SemanticsRole.menuItem,
    enabled: widget.enabled,
    expanded: AmePopupSubmenuScope.of(context).expanded,
    button: true,
    child: child,
  );
}

class AmePopupSubmenuScope extends InheritedWidget {
  const AmePopupSubmenuScope({
    required this.open,
    required this.expanded,
    required super.child,
    super.key,
  });

  final VoidCallback open;
  final bool expanded;

  static AmePopupSubmenuScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmePopupSubmenuScope>()!;

  @override
  bool updateShouldNotify(AmePopupSubmenuScope oldWidget) =>
      expanded != oldWidget.expanded || open != oldWidget.open;
}
