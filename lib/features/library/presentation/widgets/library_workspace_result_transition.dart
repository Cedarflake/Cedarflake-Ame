import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_motion.dart";
import "../../application/library_workbench_controller.dart";

/// Reveals one published result without retaining another gallery or its input.
class LibraryWorkspaceResultTransition extends StatefulWidget {
  const LibraryWorkspaceResultTransition({
    required this.destination,
    required this.hasResults,
    required this.builder,
    super.key,
  });

  final LibraryWorkspace destination;
  final bool hasResults;
  final Widget Function(BuildContext, Animation<double>) builder;

  @override
  State<LibraryWorkspaceResultTransition> createState() =>
      _LibraryWorkspaceResultTransitionState();
}

class _LibraryWorkspaceResultTransitionState
    extends State<LibraryWorkspaceResultTransition>
    with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(
    vsync: this,
    value: widget.hasResults ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _opacity.value = widget.hasResults ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant LibraryWorkspaceResultTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.hasResults) {
      _opacity.value = 0;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _opacity.value = 1;
    } else if (!oldWidget.hasResults ||
        oldWidget.destination != widget.destination) {
      _opacity.value = 0;
      AmeMotion.effects.animate(_opacity, forward: true);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _opacity);

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }
}
