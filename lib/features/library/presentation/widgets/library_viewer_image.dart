import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_motion.dart";
import "../../application/library_source_read_scheduler.dart";
import "../../domain/library_models.dart";
import "../library_preview_images.dart";
import "../coordination/library_viewer_clipboard.dart";
import "../coordination/library_viewer_source_state.dart";
import "library_image_reveal.dart";
import "library_loading_indicator.dart";
import "library_source_image.dart";
import "library_viewer_notice.dart";
import "library_viewer_chrome.dart";
import "library_viewer_launch.dart";
import "library_viewer_source_scope.dart";
import "library_viewer_transition.dart";
import "library_viewer_zoom_geometry.dart";

typedef LibraryViewerImageBuilder =
    Widget Function(BuildContext context, Widget image);

class LibraryViewerImage extends StatefulWidget {
  const LibraryViewerImage({
    required this.asset,
    required this.previewImages,
    this.sourceReadScheduler,
    this.sourceBufferLoader,
    this.opening,
    this.imageBuilder,
    this.zoomScale = 1,
    this.quarterTurns = 0,
    this.notice,
    this.operationNotice,
    this.clipboard,
    super.key,
  });

  final LibraryAsset asset;
  final LibraryPreviewImages previewImages;
  final LibrarySourceReadScheduler? sourceReadScheduler;
  final LibrarySourceBufferLoader? sourceBufferLoader;
  final LibraryViewerOpening? opening;
  final LibraryViewerImageBuilder? imageBuilder;
  final double zoomScale;
  final int quarterTurns;
  final Widget? notice;
  final Widget? operationNotice;
  final LibraryViewerClipboard? clipboard;

  @override
  State<LibraryViewerImage> createState() => _LibraryViewerImageState();
}

class _LibraryViewerImageState extends State<LibraryViewerImage> {
  late LibrarySourceImage _sourceImage;
  LibraryViewerSourceScope? _sourceScope;
  int _retryGeneration = 0;
  bool _isActive = true;
  Animation<double>? _flight;
  Widget? _preview;

  @override
  void initState() {
    super.initState();
    _sourceScope = context
        .getInheritedWidgetOfExactType<LibraryViewerSourceScope>();
    _sourceImage = _createSourceImage();
    widget.clipboard?.bind(_sourceImage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final flight = LibraryViewerFlightScope.of(context)?.animation;
    if (_flight != flight) {
      _flight?.removeStatusListener(_flightChanged);
      _flight = flight;
      _flight?.addStatusListener(_flightChanged);
    }
    _sourceScope = LibraryViewerSourceScope.maybeOf(context);
    final isActive = LibraryViewerActivity.isActiveOf(context);
    if (!isActive) {
      _isActive = false;
      widget.clipboard?.unbind(_sourceImage);
      _sourceImage.cancel();
      unawaited(_sourceImage.evict());
      return;
    }
    if (!_isActive) _retryGeneration += 1;
    _isActive = true;
    _updateSourceImage();
  }

  @override
  void didUpdateWidget(covariant LibraryViewerImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clipboard != widget.clipboard) {
      oldWidget.clipboard?.unbind(_sourceImage);
    }
    if (_isActive) _updateSourceImage();
  }

  void _updateSourceImage() {
    final nextImage = _createSourceImage();
    if (_sourceImage != nextImage) {
      _sourceImage.cancel();
      unawaited(_sourceImage.evict());
      _sourceImage = nextImage;
      _preview = null;
    }
    widget.clipboard?.bind(_sourceImage);
  }

  @override
  void dispose() {
    widget.clipboard?.unbind(_sourceImage);
    _flight?.removeStatusListener(_flightChanged);
    _sourceImage.cancel();
    unawaited(_sourceImage.evict());
    super.dispose();
  }

  void _flightChanged(AnimationStatus _) => setState(() {});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final geometry = LibraryViewerZoomGeometry(
          imageSize: Size(
            widget.asset.width.toDouble(),
            widget.asset.height.toDouble(),
          ),
          viewportSize: constraints.biggest,
          quarterTurns: widget.quarterTurns,
        );
        final quality = geometry.filterQualityForScale(
          widget.zoomScale,
          MediaQuery.devicePixelRatioOf(context),
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [_buildSource(context, quality), ?widget.notice],
        );
      },
    );
  }

  Widget _buildSource(BuildContext context, FilterQuality quality) =>
      LibraryImageReveal(
        key: ValueKey(_sourceImage),
        image: _sourceImage,
        revealIdentity: _sourceImage,
        duration: const Duration(milliseconds: 100),
        placeholder: _hasPreview ? _buildPreview() : null,
        deferReveal:
            _hasPreview &&
            !AmeMotion.reducedOf(context) &&
            (!_isActive ||
                (_flight?.status == AnimationStatus.forward &&
                    (_flight?.value ?? 1) < 1) ||
                _flight?.status == AnimationStatus.reverse),
        semanticLabel: widget.asset.relativePath,
        fit: BoxFit.contain,
        filterQuality: quality,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              _buildImage(context, child),
              if (widget.notice == null &&
                  (frame != null || wasSynchronouslyLoaded))
                ?widget.operationNotice,
              if (_isActive && frame == null && !wasSynchronouslyLoaded)
                const LibraryViewerChrome(
                  child: IgnorePointer(
                    child: LibraryLoadingIndicator(
                      key: Key("viewer-image-loading"),
                      minimumInset: 0,
                    ),
                  ),
                ),
            ],
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildFailure(context),
      );

  Widget _buildImage(BuildContext context, Widget image) =>
      widget.imageBuilder?.call(context, image) ?? image;

  Widget _buildFailure(BuildContext context) {
    if (!_hasPreview) {
      return _buildUnavailableSource();
    }
    return Image(
      image: widget.previewImages(widget.asset.previewPath),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      frameBuilder: (context, image, frame, wasSynchronouslyLoaded) {
        if (frame == null && !wasSynchronouslyLoaded) {
          return _buildUnavailableSource();
        }
        return _buildPreviewFallback(context, image);
      },
      errorBuilder: (context, error, stackTrace) => _buildUnavailableSource(),
    );
  }

  Widget _buildPreviewFallback(BuildContext context, Widget image) {
    if (widget.notice != null) return _buildImage(context, image);
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildImage(context, image),
        LibraryViewerNotice(
          icon: Symbols.broken_image_rounded,
          message: context.l10n.originalImagePreviewFallback,
          actionLabel: context.l10n.retryOriginalImage,
          onAction: _retry,
          actionKey: const Key("viewer-original-retry"),
        ),
      ],
    );
  }

  Widget _buildUnavailableSource() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.broken_image_rounded, size: 64),
          if (widget.notice == null) ...[
            const SizedBox(height: 12),
            Text(context.l10n.originalImageUnavailable),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key("viewer-original-retry"),
              onPressed: _retry,
              icon: const Icon(Symbols.refresh_rounded),
              label: Text(context.l10n.retryOriginalImage),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_preview case final preview?) return preview;
    var origin = LibraryViewerFlightScope.of(context)?.origin;
    if (origin?.locationId != widget.asset.locationId ||
        origin?.previewImage == null) {
      origin = LibraryViewerOriginScope.of(context)?.origins.findPreview(
        widget.asset.galleryEntryId,
        widget.previewImages(widget.asset.previewPath),
        asset: widget.asset,
      );
    }
    final thumbnail = origin?.previewImage;
    final image = Image(
      image: thumbnail ?? widget.previewImages(widget.asset.previewPath),
      gaplessPlayback: true,
      fit: BoxFit.contain,
      filterQuality: thumbnail == null
          ? FilterQuality.medium
          : origin!.previewQuality,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
    if (thumbnail != null) _preview = image;
    return image;
  }

  Animation<double>? _openingPreview() {
    final asset = widget.asset;
    if (!_hasCatalogPreview || asset.width * asset.height < 3840 * 2160) {
      return null;
    }
    final flight = context
        .getInheritedWidgetOfExactType<LibraryViewerFlightScope>();
    final origin = flight?.origin;
    if (flight == null ||
        flight.animation.status != AnimationStatus.forward ||
        origin?.locationId != asset.locationId ||
        origin?.previewImage == null) {
      return null;
    }
    return flight.animation;
  }

  LibrarySourceImage _createSourceImage() => LibrarySourceImage(
    widget.asset,
    retryGeneration: _retryGeneration,
    opening: widget.opening,
    openingPreview: _openingPreview(),
    scheduler:
        widget.sourceReadScheduler ??
        _sourceScope?.scheduler ??
        (throw StateError(
          "LibraryViewerImage requires a source-read scheduler",
        )),
    bufferLoader: widget.sourceBufferLoader ?? _sourceScope?.bufferLoader,
  );

  void _retry() {
    _sourceImage.cancel();
    unawaited(_sourceImage.evict());
    setState(() {
      _retryGeneration += 1;
      _sourceImage = _createSourceImage();
      _preview = null;
      widget.clipboard?.bind(_sourceImage);
    });
  }

  bool get _hasCatalogPreview =>
      widget.asset.previewStatus == LibraryPreviewStatus.ready &&
      widget.asset.previewPath.isNotEmpty;

  bool get _hasPreview => _preview != null || _hasCatalogPreview;
}
