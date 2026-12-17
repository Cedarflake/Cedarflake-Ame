import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../application/library_controller.dart";
import "../../application/library_preview_store.dart";
import "../../domain/library_asset.dart";
import "../../domain/library_people.dart";
import "../library_preview_images.dart";
import "library_image_reveal.dart";
import "library_photo_tile.dart" show libraryPreviewDecodeWidth;

class LibraryAlbumCover extends ConsumerStatefulWidget {
  const LibraryAlbumCover(
    this.asset, {
    this.fallback = Symbols.image_rounded,
    this.fit = BoxFit.cover,
    super.key,
  }) : person = null;

  LibraryAlbumCover.person(LibraryPerson group, {super.key})
    : asset = group.cover,
      person = group,
      fallback = Symbols.person_rounded,
      fit = BoxFit.cover;

  final LibraryAsset asset;
  final LibraryPerson? person;
  final IconData fallback;
  final BoxFit fit;

  @override
  ConsumerState<LibraryAlbumCover> createState() => _CoverState();
}

class _CoverState extends ConsumerState<LibraryAlbumCover> {
  late final _controller = ref.read(libraryControllerProvider.notifier);
  late Stream<void> _updates;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(LibraryAlbumCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!libraryPreviewSourcesAreCompatible(widget.asset, oldWidget.asset)) {
      _watch();
    }
  }

  void _watch() {
    final source = widget.asset;
    _updates = _controller.watchPreview(source.locationId);
    final asset = _controller.resolvePreview(source);
    if (asset.previewStatus == LibraryPreviewStatus.pending) {
      _controller.requestPreview(asset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: LayoutBuilder(
        builder: (context, bounds) => StreamBuilder<void>(
          stream: _updates,
          builder: (context, _) => _crop(
            context,
            _controller.resolvePreview(widget.asset),
            bounds.biggest,
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: widget.person == null ? photo : ClipOval(child: photo),
    );
  }

  Widget _crop(BuildContext context, LibraryAsset asset, Size size) {
    final icon = Center(child: Icon(widget.fallback, size: 22));
    final w = asset.width.toDouble();
    final h = asset.height.toDouble();
    if (asset.previewStatus != LibraryPreviewStatus.ready ||
        asset.previewPath.isEmpty ||
        w < 1 ||
        h < 1) {
      return icon;
    }
    final rect = widget.person?.bounds;
    if (rect == null) {
      final edge = libraryPreviewDecodeWidth(
        math.max(size.width / w, size.height / h) * math.max(w, h),
        MediaQuery.devicePixelRatioOf(context),
      );
      return LibraryImageReveal(
        image: ResizeImage.resizeIfNeeded(
          w >= h ? edge : null,
          h > w ? edge : null,
          ref.read(libraryPreviewImagesProvider)(asset.previewPath),
        ),
        revealIdentity: LibraryPreviewSourceIdentity.fromAsset(asset),
        fit: widget.fit,
        frameBuilder: (context, child, frame, synchronous) =>
            frame == null ? icon : child,
        errorBuilder: (context, error, trace) => icon,
      );
    }
    final centerX = (rect.left + rect.right) * w / 2;
    final centerY = (rect.top + rect.bottom) * h / 2;
    final face = math.max(
      w * (rect.right - rect.left),
      h * (rect.bottom - rect.top),
    );
    final side = (face * 1.5).clamp(1.0, math.min(w, h));
    final scale = size.shortestSide / side;
    final edge = libraryPreviewDecodeWidth(
      math.max(w, h) * scale,
      MediaQuery.devicePixelRatioOf(context),
    );
    final image = ResizeImage.resizeIfNeeded(
      w >= h ? edge : null,
      h > w ? edge : null,
      ref.read(libraryPreviewImagesProvider)(asset.previewPath),
    );
    return LibraryImageReveal(
      image: image,
      revealIdentity: LibraryPreviewSourceIdentity.fromAsset(asset),
      fit: BoxFit.fill,
      frameBuilder: (context, child, frame, synchronous) {
        if (frame == null) return icon;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -(centerX - side / 2).clamp(0.0, w - side) * scale,
              top: -(centerY - side / 2).clamp(0.0, h - side) * scale,
              width: w * scale,
              height: h * scale,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (context, error, trace) => icon,
    );
  }
}
