import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:window_manager/window_manager.dart";

import "../presentation/ame_localizations.dart";
import "../presentation/ame_overlay_semantics.dart";
import "ame_window_actions.dart";
import "window_manager_actions.dart";

final _nativeWindowProvider = Provider<Window?>((ref) {
  final actions = ref.watch(ameWindowActionsProvider);
  return actions is WindowManagerActions ? actions.window : null;
});

class AmeWindowDragRegion extends ConsumerWidget {
  const AmeWindowDragRegion({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DragToMoveArea(
      window: ref.watch(_nativeWindowProvider),
      child: child,
    );
  }
}

class AmeWindowCaptionControls extends ConsumerWidget {
  const AmeWindowCaptionControls({this.height = 40, super.key});

  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(ameWindowActionsProvider);
    final window = ref.watch(_nativeWindowProvider);
    // The gallery and viewer retain each other's toolbars during transitions.
    // Only the active toolbar owns the single native maximize hit target.
    final active =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AmeTooltip(
          message: context.l10n.windowMinimize,
          child: IconButton(
            key: const Key("window-minimize"),
            onPressed: () => unawaited(actions.minimize()),
            style: _captionButtonStyle(height),
            icon: const _CaptionSymbol(
              Symbols.horizontal_rule_rounded,
              size: 22,
            ),
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: actions.isMaximized,
          builder: (context, isMaximized, child) {
            final button = AmeTooltip(
              message: isMaximized
                  ? context.l10n.windowRestore
                  : context.l10n.windowMaximize,
              child: IconButton(
                key: const Key("window-maximize"),
                onPressed: () => unawaited(actions.toggleMaximize()),
                style: _captionButtonStyle(height),
                icon: _CaptionSymbol(
                  isMaximized
                      ? Symbols.filter_none_rounded
                      : Symbols.crop_square_rounded,
                  size: 18,
                ),
              ),
            );
            return window != null && active
                ? MaximizeButtonArea(window: window, child: button)
                : button;
          },
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: AmeTooltip(
            message: context.l10n.close,
            child: IconButton(
              key: const Key("window-close"),
              onPressed: () => unawaited(actions.close()),
              style: _captionButtonStyle(height),
              icon: const _CaptionSymbol(Symbols.close_rounded, size: 24),
            ),
          ),
        ),
      ],
    );
  }
}

class _CaptionSymbol extends StatelessWidget {
  const _CaptionSymbol(this.symbol, {required this.size});

  final IconData symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      symbol,
      size: size,
      fill: 0,
      weight: 400,
      grade: 0,
      opticalSize: 20,
    );
  }
}

ButtonStyle _captionButtonStyle(double height) {
  final diameter = height < 48 ? height : 48.0;
  return ButtonStyle(
    fixedSize: WidgetStatePropertyAll(Size.square(diameter)),
    minimumSize: WidgetStatePropertyAll(Size.square(diameter)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    shape: const WidgetStatePropertyAll(CircleBorder()),
  );
}
