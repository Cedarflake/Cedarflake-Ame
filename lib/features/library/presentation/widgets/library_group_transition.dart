import "dart:ui" as ui;

import "package:flutter/rendering.dart" show RenderAbstractViewport;
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_motion.dart";
import "../../../../app/presentation/ame_workbench_surfaces.dart";
import "../../domain/library_file_operations.dart";
import "library_gallery_exit_visuals.dart";
import "library_review_group_card.dart";

/// One live grid. Only the departing viewport's painted pixels survive the handoff.
class LibraryGroupTransition extends StatefulWidget {
  const LibraryGroupTransition({
    required this.members,
    required this.ready,
    required this.child,
    super.key,
  });

  final bool members;
  final bool ready;
  final Widget child;

  static Widget card({
    required LibraryCleanupGroup identity,
    required VoidCallback onOpen,
    required Widget Function(VoidCallback open) builder,
  }) => Builder(
    builder: (context) {
      final host = context
          .findAncestorStateOfType<_LibraryGroupTransitionState>();
      return KeyedSubtree(
        key: host?._identity == identity ? host?._returnCard : null,
        child: builder(() {
          host?._rememberCard(identity, context);
          onOpen();
        }),
      );
    },
  );

  @override
  State<LibraryGroupTransition> createState() => _LibraryGroupTransitionState();
}

class _LibraryGroupTransitionState extends State<LibraryGroupTransition>
    with SingleTickerProviderStateMixin {
  final _viewport = GlobalKey();
  final _returnCard = GlobalKey();
  LibraryCleanupGroup? _identity;
  Rect? _origin;
  ui.Image? _departing;
  late final AnimationController _clock;
  late final _progress = CurvedAnimation(
    parent: _clock,
    curve: Curves.easeInOutCubicEmphasized,
    reverseCurve: Curves.easeInOutCubicEmphasized.flipped,
  );
  late final _listOpacity = ReverseAnimation(
    _progress.drive(CurveTween(curve: const Interval(0, .85))),
  );

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      value: widget.members ? 1 : 0,
      duration: Durations.medium3,
      reverseDuration: Durations.medium1,
    )..addStatusListener(_settled);
  }

  Rect? _cardRect(BuildContext? card) {
    final box = card?.findRenderObject();
    final viewport = _viewport.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        viewport is! RenderBox ||
        !viewport.attached ||
        !viewport.hasSize) {
      return null;
    }
    var rect = MatrixUtils.transformRect(
      box.getTransformTo(viewport),
      Offset.zero & box.size,
    ).intersect(Offset.zero & viewport.size);
    final grid = RenderAbstractViewport.maybeOf(box);
    if (grid != null) {
      rect = rect.intersect(
        MatrixUtils.transformRect(
          grid.getTransformTo(viewport),
          grid.paintBounds,
        ),
      );
    }
    // The two headers have different heights. Both grids share a bottom edge.
    if (rect.isEmpty || !rect.isFinite) return null;
    return rect.translate(0, -viewport.size.height);
  }

  void _rememberCard(LibraryCleanupGroup identity, BuildContext card) {
    _identity = identity;
    _origin = _cardRect(card);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AmeMotion.disabledOf(context)) _finish();
  }

  @override
  void didUpdateWidget(LibraryGroupTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.members == oldWidget.members) return;
    _clearImage();
    if (AmeMotion.disabledOf(context) ||
        _identity == null ||
        _clock.value == (widget.members ? 1 : 0)) {
      _finish();
      return;
    }
    _departing = LibraryGalleryPaintBoundary.captureViewport(
      _viewport,
      MediaQuery.devicePixelRatioOf(context),
    );
    if (_departing == null && !widget.members) {
      _finish();
    } else if (widget.members) {
      _clock.forward();
    } else {
      // Wait for PageStorage and the lazy grid to position the matching card.
      // A changed list may have removed it or put it outside the viewport.
      _clock.stop();
      final departing = _departing;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.members || departing != _departing) return;
        _origin = _cardRect(_returnCard.currentContext);
        _clock.reverse();
      });
    }
  }

  void _settled(AnimationStatus status) {
    if (_departing == null || status.isAnimating) return;
    setState(_clearImage);
  }

  void _clearImage() {
    _departing?.dispose();
    _departing = null;
  }

  void _finish() {
    _clearImage();
    _clock.value = widget.members ? 1 : 0;
  }

  @override
  void dispose() {
    _clearImage();
    _progress.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = LibraryGalleryPaintBoundary(
      key: _viewport,
      child: AmeStateTransition(
        key: ValueKey(widget.members),
        active: widget.ready,
        motion: AmeMotion.fastEffects,
        child: widget.child,
        builder: (_, opacity, child) =>
            FadeTransition(opacity: opacity, child: child),
      ),
    );
    final image = _departing;
    final previous = image == null
        ? const SizedBox.shrink()
        : IgnorePointer(
            child: ExcludeSemantics(
              child: RawImage(
                image: image,
                fit: BoxFit.fitWidth,
                alignment: widget.members
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
              ),
            ),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _listOpacity,
          child: widget.members ? previous : content,
        ),
        if (widget.members || image != null)
          IgnorePointer(
            ignoring: !widget.members,
            child: _memberSurface(widget.members ? content : previous),
          ),
      ],
    );
  }

  Widget _memberSurface(Widget child) {
    final cardColor = Theme.of(context).colorScheme.surfaceContainerLow;
    final surface = AmeWorkbenchSurfaces.of(context).content;
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.biggest;
        return AnimatedBuilder(
          animation: _progress,
          child: child,
          builder: (context, content) {
            final t = _progress.value;
            final origin = _origin;
            if (origin == null || size.isEmpty) {
              return Opacity(opacity: t, child: content);
            }
            final frame = Rect.lerp(
              origin.translate(0, size.height),
              Offset.zero & size,
              t,
            )!;
            // Fit by width, keeping the first row inside the moving surface.
            // The live grid always lays out at its final size.
            final scale = frame.width / size.width;
            return Opacity(
              opacity: const Interval(0, .25).transform(t),
              child: ClipRRect(
                clipper: _GroupClip(frame, t),
                clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
                child: ColoredBox(
                  color: Color.lerp(cardColor, surface, t)!,
                  child: Opacity(
                    opacity: const Interval(0, .75).transform(t),
                    child: Transform(
                      transform: Matrix4.identity()
                        ..translateByDouble(frame.left, frame.top, 0, 1)
                        ..scaleByDouble(scale, scale, 1, 1),
                      child: content,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _GroupClip extends CustomClipper<RRect> {
  const _GroupClip(this.frame, this.progress);

  final Rect frame;
  final double progress;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    frame,
    Radius.circular(LibraryReviewGroupCard.radius * (1 - progress)),
  );

  @override
  bool shouldReclip(_GroupClip oldClipper) =>
      oldClipper.frame != frame || oldClipper.progress != progress;
}
