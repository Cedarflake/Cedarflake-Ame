import "package:material_ui/material_ui.dart";

/// Keep expressive button shapes local to command surfaces.
class AmeActionTheme extends StatelessWidget {
  const AmeActionTheme({required this.child, super.key}) : _toolbar = false;

  AmeActionTheme.toolbar({
    required List<Widget> actions,
    Widget? trailing,
    super.key,
  }) : _toolbar = true,
       child = Row(
         mainAxisSize: MainAxisSize.min,
         children: [
           for (final action in actions)
             Padding(
               padding: const EdgeInsets.symmetric(horizontal: _gutter),
               child: action,
             ),
           ?trailing,
         ],
       );

  // Move part of each M3 small button's 16 dp inset outside the state layer.
  // Adjacent backgrounds separate without moving icons or labels.
  static const _gutter = 2.0;
  final bool _toolbar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = TextButtonTheme.of(context).style;
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: _toolbar
            ? (style ?? const ButtonStyle()).copyWith(
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 16 - _gutter),
                ),
              )
            : style,
        variant: StyleVariant.material3Expressive,
      ),
      child: FilledButtonTheme(
        data: FilledButtonThemeData(
          style: FilledButtonTheme.of(context).style,
          variant: StyleVariant.material3Expressive,
        ),
        child: child,
      ),
    );
  }
}
