import "dart:async";

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "ame_menu_style.dart";
import "ame_popup_menu_level.dart";
import "ame_popup_menu_panel.dart";
import "ame_popup_submenu.dart";

class AmePopupMenuTree<T> extends StatefulWidget {
  const AmePopupMenuTree({
    required this.position,
    required this.width,
    required this.maximumHeight,
    required this.openAboveAnchor,
    required this.items,
    this.header,
    required this.initialValue,
    required this.animation,
    required this.reduceMotion,
    super.key,
  });

  final RelativeRect position;
  final double width;
  final double? maximumHeight;
  final bool openAboveAnchor;
  final List<PopupMenuEntry<T>> items;
  final Widget? header;
  final T? initialValue;
  final Animation<double> animation;
  final bool reduceMotion;

  @override
  State<AmePopupMenuTree<T>> createState() => _AmePopupMenuTreeState<T>();
}

class _AmePopupMenuTreeState<T> extends State<AmePopupMenuTree<T>>
    with TickerProviderStateMixin {
  final _active = <AmePopupMenuLevel<T>>[];
  final _retiring = <AmePopupMenuLevel<T>>[];
  final _treeKey = GlobalKey();
  Timer? _hoverTimer;
  Size? _viewport;

  @override
  void initState() {
    super.initState();
    final root = AmePopupMenuLevel<T>(
      depth: 0,
      items: widget.items,
      width: widget.width,
      animation: widget.animation,
    );
    _active.add(root);
    widget.animation.addStatusListener(_routeStatusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final initialValue = widget.initialValue;
      if (initialValue == null) return;
      final index = widget.items.indexWhere(
        (item) => item.represents(initialValue),
      );
      if (index >= 0) {
        final itemContext = root.keys[index].currentContext;
        if (itemContext != null) {
          unawaited(Scrollable.ensureVisible(itemContext));
        }
      }
    });
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    widget.animation.removeStatusListener(_routeStatusChanged);
    for (final level in [..._active, ..._retiring]) {
      level.dispose();
    }
    super.dispose();
  }

  void _routeStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.reverse) return;
    _hoverTimer?.cancel();
    for (final level in _active.skip(1)) {
      level.stop();
      level.controller?.reverse();
    }
    setState(() {});
  }

  FocusNode? _entryFocus(AmePopupMenuLevel<T> level, int index) {
    for (final node in level.focusNodes[index].descendants) {
      if (node.canRequestFocus && !node.skipTraversal) return node;
    }
    return null;
  }

  void _focusFirst(AmePopupMenuLevel<T> level) {
    for (var index = 0; index < level.items.length; index += 1) {
      final focus = _entryFocus(level, index);
      if (focus != null) {
        focus.requestFocus();
        return;
      }
    }
    level.scope.requestFocus();
  }

  void _hover(AmePopupMenuLevel<T> level, int index) {
    if (level.hoveredIndex == index || !_active.contains(level)) return;
    level.hoveredIndex = index;
    _hoverTimer?.cancel();
    _entryFocus(level, index)?.requestFocus();
    if (level.items[index] is AmePopupSubmenuItem<T>) {
      _hoverTimer = Timer(AmeMenuTransition.duration, () {
        if (mounted &&
            _active.contains(level) &&
            level.hoveredIndex == index &&
            level.focusNodes[index].hasFocus) {
          _openSubmenu(level, index);
        }
      });
    } else {
      _closeFrom(level.depth + 1, restoreFocus: false);
    }
  }

  void _openFocusedSubmenu(AmePopupMenuLevel<T> level) {
    final index = level.focusNodes.indexWhere((node) => node.hasFocus);
    if (index >= 0) _openSubmenu(level, index, focusFirst: true);
  }

  void _entryFocused(AmePopupMenuLevel<T> level, int index, bool focused) {
    final childDepth = level.depth + 1;
    // A pending pointer switch leaves the current submenu reachable diagonally.
    if (focused &&
        !(_hoverTimer?.isActive ?? false) &&
        _active.contains(level) &&
        _active.length > childDepth &&
        _active[childDepth].parentIndex != index) {
      _closeFrom(childDepth, restoreFocus: false);
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _cancelPointerHover();
    }
    return KeyEventResult.ignored;
  }

  void _cancelPointerHover() {
    _hoverTimer?.cancel();
    for (final level in _active) {
      level.hoveredIndex = null;
    }
  }

  void _openSubmenu(
    AmePopupMenuLevel<T> parent,
    int index, {
    bool focusFirst = false,
  }) {
    if (focusFirst) _cancelPointerHover();
    _hoverTimer?.cancel();
    if (!_active.contains(parent) || !widget.animation.isForwardOrCompleted) {
      return;
    }
    final item = parent.items[index];
    if (item is! AmePopupSubmenuItem<T> ||
        !item.enabled ||
        item.items.isEmpty) {
      return;
    }
    final depth = parent.depth + 1;
    if (_active.length > depth && _active[depth].parentIndex == index) {
      if (focusFirst) _focusFirst(_active[depth]);
      return;
    }
    final anchor = parent.keys[index].currentContext?.findRenderObject();
    final tree = _treeKey.currentContext?.findRenderObject();
    if (anchor is! RenderBox || tree is! RenderBox) return;
    final anchorRect =
        anchor.localToGlobal(Offset.zero, ancestor: tree) & anchor.size;
    _closeFrom(depth, restoreFocus: false);
    final controller = AnimationController(
      vsync: this,
      duration: widget.reduceMotion
          ? Duration.zero
          : AmeMenuTransition.duration,
    );
    final curve = CurvedAnimation(
      parent: controller,
      curve: AmeMenuTransition.curve,
      reverseCurve: AmeMenuTransition.reverseCurve,
    );
    final level = AmePopupMenuLevel<T>(
      depth: depth,
      parentIndex: index,
      anchor: anchorRect,
      items: item.items,
      width:
          item.menuWidth ??
          amePopupMenuContentWidth(
            context: context,
            labels: item.labels,
            shortcuts: item.shortcuts,
            hasContentIcon: item.hasContentIcon,
            leadingIconWidth: item.leadingIconWidth,
          ),
      animation: curve,
      controller: controller,
      curve: curve,
    );
    setState(() => _active.add(level));
    if (item.source case final source?) {
      level.bind(source, (page) {
        if (!mounted ||
            !_active.contains(level) ||
            !widget.animation.isForwardOrCompleted) {
          return;
        }
        final enter =
            focusFirst &&
            (parent.focusNodes[index].hasFocus || level.scope.hasFocus);
        if (_active.length > depth + 1) {
          _closeFrom(depth + 1, restoreFocus: false);
        }
        setState(() => level.replace(page));
        if (enter) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                _active.contains(level) &&
                level.scope.focusedChild == null &&
                (parent.focusNodes[index].hasFocus || level.scope.hasFocus)) {
              _focusFirst(level);
            }
          });
        }
      });
    }
    controller.forward();
    if (focusFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _active.contains(level) &&
            parent.focusNodes[index].hasFocus) {
          _focusFirst(level);
        }
      });
    }
  }

  void _closeFrom(int depth, {bool restoreFocus = true}) {
    _hoverTimer?.cancel();
    if (depth == 0) {
      Navigator.of(context).pop();
      return;
    }
    if (_active.length <= depth) return;
    final parent = _active[depth - 1];
    final parentIndex = _active[depth].parentIndex;
    final removed = _active.sublist(depth);
    setState(() {
      _active.removeRange(depth, _active.length);
      for (final level in removed) {
        for (final previous
            in _retiring
                .where((other) => other.depth == level.depth)
                .toList()) {
          _retiring.remove(previous);
          previous.dispose();
        }
        level.stop();
        _retiring.add(level);
        unawaited(_retire(level));
      }
    });
    if (restoreFocus) _entryFocus(parent, parentIndex)?.requestFocus();
  }

  Future<void> _retire(AmePopupMenuLevel<T> level) async {
    try {
      await level.controller!.reverse().orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || !_retiring.contains(level)) return;
    setState(() => _retiring.remove(level));
    level.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (_viewport != null && _viewport != size && _active.length > 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _closeFrom(1);
        });
      }
      _viewport = size;
      return Stack(
        key: _treeKey,
        children: [
          for (final level in [..._retiring, ..._active]) _buildLevel(level),
        ],
      );
    },
  );

  Widget _buildLevel(AmePopupMenuLevel<T> level) {
    final closing =
        _retiring.contains(level) ||
        widget.animation.status == AnimationStatus.reverse;
    return Positioned.fill(
      key: ObjectKey(level),
      child: ExcludeSemantics(
        excluding: closing,
        child: ExcludeFocus(
          excluding: closing,
          child: IgnorePointer(
            ignoring: closing,
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (_) {
                _closeFrom(level.depth + 1);
                return false;
              },
              child: AmePopupMenuPanel(
                position: widget.position,
                submenuAnchor: level.anchor,
                width: level.width,
                maximumHeight: level.depth == 0 || !widget.openAboveAnchor
                    ? widget.maximumHeight
                    : null,
                openAboveAnchor: widget.openAboveAnchor,
                animation: level.animation,
                itemCount: level.items.length,
                header: level.depth == 0 ? widget.header : null,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                        level.scope.nextFocus(),
                    const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                        level.scope.previousFocus(),
                    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                        _openFocusedSubmenu(level),
                    const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
                      if (_active.length > 1) {
                        _closeFrom(_active.length - 1);
                      }
                    },
                    const SingleActivator(LogicalKeyboardKey.escape): () =>
                        _closeFrom(_active.length - 1),
                  },
                  child: FocusScope(
                    node: level.scope,
                    autofocus: level.depth == 0,
                    onKeyEvent: _handleKey,
                    child: FocusTraversalGroup(
                      policy: WidgetOrderTraversalPolicy(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var index = 0;
                            index < level.items.length;
                            index += 1
                          )
                            _buildEntry(level, index),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntry(AmePopupMenuLevel<T> level, int index) {
    final item = level.items[index];
    final selected =
        widget.initialValue != null && item.represents(widget.initialValue);
    final unit = 1 / (level.items.length + 1.5);
    final expanded =
        _active.length > level.depth + 1 &&
        _active[level.depth + 1].parentIndex == index;
    return Focus(
      focusNode: level.focusNodes[index],
      onFocusChange: (focused) => _entryFocused(level, index, focused),
      child: MouseRegion(
        onHover: (_) => _hover(level, index),
        onExit: (_) {
          level.hoveredIndex = null;
          _hoverTimer?.cancel();
        },
        child: AmePopupSubmenuScope(
          open: () {
            _entryFocus(level, index)?.requestFocus();
            _openSubmenu(level, index);
          },
          expanded: expanded,
          child: FadeTransition(
            key: level.keys[index],
            // Keyboard traversal starts at opening, before the staggered fade.
            alwaysIncludeSemantics: true,
            opacity: level.animation.drive(
              CurveTween(
                curve: Interval(
                  (index + 1) * unit,
                  ((index + 2.5) * unit).clamp(0, 1),
                ),
              ),
            ),
            child: CallbackShortcuts(
              bindings: {
                if (item is AmePopupSubmenuItem<T> && item.value == null) ...{
                  const SingleActivator(LogicalKeyboardKey.enter): () =>
                      _openSubmenu(level, index, focusFirst: true),
                  const SingleActivator(LogicalKeyboardKey.space): () =>
                      _openSubmenu(level, index, focusFirst: true),
                },
              },
              child: selected
                  ? ColoredBox(
                      color: Theme.of(context).highlightColor,
                      child: item,
                    )
                  : item,
            ),
          ),
        ),
      ),
    );
  }
}
