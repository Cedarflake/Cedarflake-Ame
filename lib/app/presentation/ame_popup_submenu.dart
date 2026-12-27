import "dart:ui" show SemanticsRole;

import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "ame_menu_style.dart";
import "ame_overlay_semantics.dart";

typedef AmeSubmenuPage<T> = ({List<PopupMenuEntry<T>> items, double width});

// Only active submenus subscribe. The returned callback retires the subscription.
typedef AmeSubmenuSource<T> =
    VoidCallback Function(ValueChanged<AmeSubmenuPage<T>> publish);

class AmePopupSubmenuItem<T> extends PopupMenuItem<T> {
  const AmePopupSubmenuItem({
    required this.items,
    required this.labels,
    required super.child,
    this.shortcuts = const [],
    this.menuWidth,
    this.hasContentIcon = true,
    this.leadingIconWidth = 0,
    this.source,
    this.openLabel,
    super.value,
    super.enabled,
    super.key,
  });

  final AmeSubmenuSource<T>? source;
  final String? openLabel;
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
  void handleTap() {
    if (widget.value == null) {
      AmePopupSubmenuScope.of(context).open();
    } else {
      super.handleTap();
    }
  }

  @override
  Widget buildChild() => Row(
    children: [
      Expanded(child: widget.child!),
      if (widget.value == null) ...[
        const SizedBox(width: AmeMenuMetrics.iconLabelGap),
        const Icon(
          Symbols.chevron_right_rounded,
          size: AmeMenuMetrics.iconSize,
        ),
      ] else
        ExcludeFocus(
          child: AmeTooltip(
            message:
                widget.openLabel ??
                MaterialLocalizations.of(context).showMenuTooltip,
            child: IconButton(
              onPressed: widget.enabled
                  ? AmePopupSubmenuScope.of(context).open
                  : null,
              icon: const Icon(
                Symbols.chevron_right_rounded,
                size: AmeMenuMetrics.iconSize,
              ),
            ),
          ),
        ),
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
