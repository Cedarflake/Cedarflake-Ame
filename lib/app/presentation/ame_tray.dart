import "package:material_ui/material_ui.dart";

import "ame_action_theme.dart";
import "ame_motion.dart";

Future<T?> showAmeTray<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool enableDrag = false,
  bool useSafeArea = true,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: useSafeArea,
  enableDrag: enableDrag,
  sheetAnimationStyle: AmeMotion.reducedOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Durations.medium1,
          reverseDuration: Durations.short4,
        ),
  builder: (context) => AmeActionTheme(
    child: AmeContentResize(child: Builder(builder: builder)),
  ),
);

class AmeTray extends StatelessWidget {
  const AmeTray({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: child,
      ),
    ),
  );
}
