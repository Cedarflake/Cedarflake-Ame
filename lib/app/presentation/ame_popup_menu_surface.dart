import "package:material_ui/material_ui.dart";

/// Carries the toolbar's upward menu origin into its captured popup route.
class AmePopupMenuSurface extends InheritedTheme {
  const AmePopupMenuSurface({required super.child, super.key});

  static AmePopupMenuSurface? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmePopupMenuSurface>();

  @override
  Widget wrap(BuildContext context, Widget child) {
    return AmePopupMenuSurface(child: child);
  }

  @override
  bool updateShouldNotify(AmePopupMenuSurface oldWidget) => false;
}
