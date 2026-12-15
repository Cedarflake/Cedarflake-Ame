import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_motion.dart";
import "../../application/library_workbench_controller.dart";
import "../coordination/library_workspace_result_handoff.dart";

/// Hands one mounted result from its exit motion to the latest publication.
class LibraryWorkspaceResultTransition extends StatefulWidget {
  const LibraryWorkspaceResultTransition({
    required this.destination,
    required this.hasResults,
    required this.builder,
    required this.handoff,
    super.key,
  });

  final LibraryWorkspace destination;
  final bool hasResults;
  final LibraryWorkspaceResultHandoff handoff;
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
  )..addStatusListener(_handleStatus);
  Widget? _displayedChild;
  bool _isExiting = false;
  Object? _pendingEntry;

  void _scheduleEntry() {
    final entry = Object();
    _pendingEntry = entry;
    bool isCurrent() => mounted && identical(_pendingEntry, entry);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isCurrent()) return;
      // Mount, apply post-layout geometry, then let the frame clock catch up.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isCurrent()) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!isCurrent()) return;
          _pendingEntry = null;
          _startEntry();
        });
        WidgetsBinding.instance.scheduleFrame();
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void _startEntry() {
    if (!mounted || _isExiting || !widget.hasResults) return;
    if (_skipMotion) {
      _opacity.value = 1;
    } else {
      AmeMotion.fadeThrough.animate(_opacity, forward: true);
    }
  }

  bool get _skipMotion => AmeMotion.disabledOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_skipMotion) {
      _settleWithoutMotion();
    }
  }

  @override
  void didUpdateWidget(covariant LibraryWorkspaceResultTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_skipMotion) {
      _settleWithoutMotion();
      return;
    }
    if (_isExiting) return;

    final changedDestination =
        oldWidget.destination != widget.destination ||
        (widget.destination == LibraryWorkspace.albums &&
            widget.handoff.isAwaitingExit);
    if (changedDestination || !widget.hasResults) _pendingEntry = null;
    if ((changedDestination || !widget.hasResults) &&
        _opacity.value > 0 &&
        _displayedChild != null) {
      _isExiting = true;
      AmeMotion.fadeThrough.animate(_opacity, forward: false);
    } else if (widget.hasResults &&
        (!oldWidget.hasResults || changedDestination)) {
      _scheduleEntry();
    } else if (!widget.hasResults) {
      _opacity.value = 0;
    }
    if (!_isExiting) _scheduleRelease();
  }

  void _handleStatus(AnimationStatus status) {
    if (!_isExiting || status != AnimationStatus.dismissed) return;
    setState(() => _isExiting = false);
    widget.handoff.release();
    if (widget.hasResults) {
      _scheduleEntry();
    }
  }

  void _scheduleRelease() {
    if (!widget.handoff.isAwaitingExit) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isExiting) return;
      widget.handoff.release();
      if (widget.hasResults && _opacity.value == 0 && !_opacity.isAnimating) {
        if (_skipMotion) {
          _opacity.value = 1;
        } else {
          _scheduleEntry();
        }
      }
    });
  }

  void _settleWithoutMotion() {
    _pendingEntry = null;
    _isExiting = false;
    _opacity.value = widget.hasResults && !widget.handoff.isAwaitingExit
        ? 1
        : 0;
    _scheduleRelease();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isExiting) _displayedChild = widget.builder(context, _opacity);
    return ExcludeFocus(
      excluding: _isExiting,
      child: ExcludeSemantics(
        excluding: _isExiting,
        child: IgnorePointer(
          ignoring: _isExiting,
          child: TickerMode(enabled: !_isExiting, child: _displayedChild!),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }
}
