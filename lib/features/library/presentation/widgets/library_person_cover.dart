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

class LibraryPersonCover extends ConsumerStatefulWidget {
  const LibraryPersonCover(this.person, {super.key});
  final LibraryPerson person;

  @override
  ConsumerState<LibraryPersonCover> createState() => _CoverState();
}

class _CoverState extends ConsumerState<LibraryPersonCover> {
  static const _size = 44.0;
  late final _controller = ref.read(libraryControllerProvider.notifier);
  late Stream<void> _updates;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(LibraryPersonCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!libraryPreviewSourcesAreCompatible(
      widget.person.cover,
      oldWidget.person.cover,
    )) {
      _watch();
    }
  }

  void _watch() {
    final source = widget.person.cover;
    _updates = _controller.watchPreview(source.locationId);
    final asset = _controller.resolvePreview(source);
    if (asset.previewStatus == LibraryPreviewStatus.pending) {
      _controller.requestPreview(asset);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipOval(
        child: SizedBox.square(
          dimension: _size,
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: StreamBuilder<void>(
              stream: _updates,
              builder: (context, _) => _crop(
                context,
                _controller.resolvePreview(widget.person.cover),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _crop(BuildContext context, LibraryAsset asset) {
    const icon = Icon(Symbols.person_rounded, size: 22);
    final w = asset.width.toDouble();
    final h = asset.height.toDouble();
    if (asset.previewStatus != LibraryPreviewStatus.ready ||
        asset.previewPath.isEmpty ||
        w < 1 ||
        h < 1) {
      return icon;
    }
    final rect = widget.person.bounds;
    final centerX = (rect.left + rect.right) * w / 2;
    final centerY = (rect.top + rect.bottom) * h / 2;
    final face = math.max(
      w * (rect.right - rect.left),
      h * (rect.bottom - rect.top),
    );
    final side = (face * 1.5).clamp(1.0, math.min(w, h));
    final scale = _size / side;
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
