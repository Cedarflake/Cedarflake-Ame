import "dart:async";
import "dart:math" as math;

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "ame_menu.dart";
import "ame_menu_panel.dart";

class AmeMenuEntry {
  const AmeMenuEntry.action({
    required this.key,
    required this.label,
    required this.icon,
    required this.onSelected,
    this.shortcut,
  }) : children = const [];

  const AmeMenuEntry.submenu({
    required this.key,
    required this.label,
    required this.icon,
    required this.children,
  }) : onSelected = null,
       shortcut = null;

  final Key key;
  final String label;
  final IconData icon;
  final String? shortcut;
  final VoidCallback? onSelected;
  final List<AmeMenuEntry> children;
}

class AmeCascadingMenuButton extends StatefulWidget {
  const AmeCascadingMenuButton({
    required this.entries,
    required this.builder,
    super.key,
  });

  final List<AmeMenuEntry> entries;
  final Widget Function(BuildContext, VoidCallback, FocusNode) builder;

  @override
  State<AmeCascadingMenuButton> createState() => _AmeCascadingMenuButtonState();
}

class _AmeCascadingMenuButtonState extends State<AmeCascadingMenuButton> {
  final _controller = MenuController();
  final _focus = FocusNode(debugLabel: "Ame menu button");

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MenuLevel(
    entries: widget.entries,
    controller: _controller,
    anchorFocus: _focus,
    isSubmenu: false,
    select: (action) {
      _controller.close();
      _focus.requestFocus();
      action();
    },
    builder: (context, open) => widget.builder(context, open, _focus),
  );
}

class _MenuLevel extends StatefulWidget {
  const _MenuLevel({
    required this.entries,
    required this.controller,
    required this.anchorFocus,
    required this.select,
    required this.builder,
    this.isSubmenu = true,
  });

  final List<AmeMenuEntry> entries;
  final MenuController controller;
  final FocusNode anchorFocus;
  final ValueChanged<VoidCallback> select;
  final Widget Function(BuildContext, VoidCallback) builder;
  final bool isSubmenu;

  @override
  State<_MenuLevel> createState() => _MenuLevelState();
}

class _MenuLevelState extends State<_MenuLevel>
    with SingleTickerProviderStateMixin {
  final _scope = FocusScopeNode(debugLabel: "Ame menu items");
  late final _animation = AnimationController(
    vsync: this,
    duration: AmeMenuTransition.duration,
    reverseDuration: AmeMenuTransition.duration,
  );
  late final _curve = CurvedAnimation(
    parent: _animation,
    curve: AmeMenuTransition.curve,
    reverseCurve: AmeMenuTransition.reverseCurve,
  );

  @override
  void dispose() {
    _scope.dispose();
    _curve.dispose();
    _animation.dispose();
    super.dispose();
  }

  void _open(Offset? position, VoidCallback show) {
    if (widget.controller.isOpen && _animation.isForwardOrCompleted) {
      _scope.requestFocus();
      return;
    }
    show();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = 1;
    } else {
      unawaited(_animation.forward());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _animation.isForwardOrCompleted) _scope.requestFocus();
    });
  }

  Future<void> _close(VoidCallback hide) async {
    if (!_animation.isForwardOrCompleted) return;
    if (_scope.hasFocus) widget.anchorFocus.requestFocus();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = 0;
    } else {
      try {
        await _animation.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    hide();
  }

  @override
  Widget build(BuildContext context) => RawMenuAnchor(
    controller: widget.controller,
    childFocusNode: widget.anchorFocus,
    useRootOverlay: true,
    consumeOutsideTaps: true,
    onOpenRequested: _open,
    onCloseRequested: _close,
    builder: (context, controller, child) => widget.builder(context, () {
      if (!widget.isSubmenu && _animation.isForwardOrCompleted) {
        controller.close();
      } else {
        controller.open();
      }
    }),
    overlayBuilder: (context, info) {
      final width = widget.entries.fold<double>(
        AmeMenuMetrics.minimumWidth,
        (width, entry) => math.max(
          width,
          amePopupMenuContentWidth(
            context: context,
            labels: [entry.label],
            shortcuts: [?entry.shortcut],
            leadingIconWidth: entry.children.isEmpty
                ? 0
                : AmeMenuMetrics.iconSize,
          ),
        ),
      );
      return AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final closing = !_animation.isForwardOrCompleted;
          return ExcludeSemantics(
            excluding: closing,
            child: ExcludeFocus(
              excluding: closing,
              child: IgnorePointer(
                ignoring: closing,
                child: AmeMenuPanel(
                  anchor: info,
                  isSubmenu: widget.isSubmenu,
                  width: width,
                  animation: _curve,
                  onDismiss: widget.controller.close,
                  child: child!,
                ),
              ),
            ),
          );
        },
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
            SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
            SingleActivator(LogicalKeyboardKey.arrowRight):
                DoNothingAndStopPropagationIntent(),
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
            SingleActivator(LogicalKeyboardKey.arrowLeft): DismissIntent(),
            SingleActivator(LogicalKeyboardKey.tab): DismissIntent(),
            SingleActivator(LogicalKeyboardKey.tab, shift: true):
                DismissIntent(),
          },
          child: Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  widget.controller.close();
                  return null;
                },
              ),
            },
            child: FocusScope(
              node: _scope,
              autofocus: true,
              child: FocusTraversalGroup(
                policy: WidgetOrderTraversalPolicy(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, entry) in widget.entries.indexed)
                      _MenuEntryButton(
                        key: entry.key,
                        entry: entry,
                        autofocus: index == 0,
                        select: widget.select,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MenuEntryButton extends StatefulWidget {
  const _MenuEntryButton({
    required this.entry,
    required this.autofocus,
    required this.select,
    super.key,
  });

  final AmeMenuEntry entry;
  final bool autofocus;
  final ValueChanged<VoidCallback> select;

  @override
  State<_MenuEntryButton> createState() => _MenuEntryButtonState();
}

class _MenuEntryButtonState extends State<_MenuEntryButton> {
  final _focus = FocusNode();
  final _controller = MenuController();
  Timer? _hover;

  @override
  void dispose() {
    _hover?.cancel();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    if (entry.children.isEmpty) {
      return _button(
        onPressed: entry.onSelected == null
            ? null
            : () => widget.select(entry.onSelected!),
        onHover: (hovered) {
          if (hovered) MenuController.maybeOf(context)?.closeChildren();
        },
      );
    }
    return _MenuLevel(
      entries: entry.children,
      controller: _controller,
      anchorFocus: _focus,
      select: widget.select,
      builder: (context, open) => Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
          SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
          SingleActivator(LogicalKeyboardKey.arrowLeft): DismissIntent(),
        },
        child: _button(
          onPressed: open,
          onHover: (hovered) {
            _hover?.cancel();
            if (hovered) {
              _hover = Timer(AmeMenuTransition.duration, () {
                if (mounted && _focus.hasFocus) open();
              });
            }
          },
        ),
      ),
    );
  }

  Widget _button({
    required VoidCallback? onPressed,
    ValueChanged<bool>? onHover,
  }) {
    final entry = widget.entry;
    return MenuItemButton(
      overflowAxis: Axis.vertical,
      focusNode: _focus,
      autofocus: widget.autofocus,
      closeOnActivate: false,
      onPressed: onPressed,
      onHover: onHover,
      trailingIcon: entry.children.isEmpty
          ? null
          : const Icon(Icons.chevron_right),
      child: AmeMenuItemContent(
        icon: entry.icon,
        label: entry.label,
        shortcut: entry.shortcut,
      ),
    );
  }
}
