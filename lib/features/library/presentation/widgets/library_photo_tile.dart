import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/presentation/ame_popup_menu_position.dart";
import "../../application/library_controller.dart";
import "../../application/library_preview_queue.dart";
import "../../application/library_preview_store.dart";
import "../../domain/library_models.dart";
import "../../domain/library_organization.dart";
import "../library_preview_images.dart";
import "library_conflict_label.dart";
import "library_cover_preview_size.dart";
import "library_image_reveal.dart";
import "../coordination/library_photo_context_menu.dart";
import "library_photo_tile_actions.dart";
import "library_preview_feedback.dart";
import "library_viewer_launch.dart";
import "library_viewer_card_overlays.dart";

int libraryPreviewDecodeWidth(double logicalWidth, double devicePixelRatio) {
  final requestedWidth = (logicalWidth * devicePixelRatio).round().clamp(
    1,
    512,
  );
  if (requestedWidth <= 128) {
    return 128;
  }
  if (requestedWidth <= 256) {
    return 256;
  }
  return 512;
}

class LibraryPhotoTile extends ConsumerStatefulWidget {
  const LibraryPhotoTile({
    required this.asset,
    required this.width,
    required this.height,
    required this.isSelecting,
    required this.isSelected,
    required this.onOpen,
    required this.onToggleSelection,
    required this.onViewInformation,
    required this.onCopyPath,
    required this.onRevealFile,
    this.onFindRelated,
    super.key,
  });

  final LibraryAsset asset;
  final double width;
  final double height;
  final bool isSelecting;
  final bool isSelected;
  final ValueChanged<LibraryAsset> onOpen;
  final ValueChanged<LibraryAsset> onToggleSelection;
  final ValueChanged<LibraryAsset> onViewInformation;
  final ValueChanged<LibraryAsset> onCopyPath;
  final ValueChanged<LibraryAsset> onRevealFile;
  final ValueChanged<LibraryAsset>? onFindRelated;

  @override
  ConsumerState<LibraryPhotoTile> createState() => _LibraryPhotoTileState();
}

class _LibraryPhotoTileState extends ConsumerState<LibraryPhotoTile> {
  final FocusNode _focusNode = FocusNode(debugLabel: "Library photo tile");
  final _contextMenu = LibraryPhotoContextMenu();
  late final LibraryController _controller;
  late Stream<void> _previewChanges;
  LibraryPreviewSourceIdentity? _previewRepairSource;
  bool _isHovered = false;
  bool _isFocused = false;
  bool _isRetrying = false;
  bool _isPreviewUpdateRequired = false;
  int _retryGeneration = 0;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(libraryControllerProvider.notifier);
    _previewChanges = _controller.watchPreview(widget.asset.locationId);
  }

  @override
  void didUpdateWidget(covariant LibraryPhotoTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final locationChanged =
        oldWidget.asset.locationId != widget.asset.locationId;
    if (locationChanged) {
      _previewChanges = _controller.watchPreview(widget.asset.locationId);
    }
    if (locationChanged ||
        !libraryPreviewSourcesAreCompatible(oldWidget.asset, widget.asset)) {
      _previewRepairSource = null;
      _retryGeneration++;
      _isRetrying = false;
      _isPreviewUpdateRequired = false;
    }
  }

  @override
  void dispose() {
    _retryGeneration++;
    _contextMenu.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelectionVisible =
        _isHovered || _isFocused || widget.isSelecting || widget.isSelected;
    return LibraryViewerLaunch(
      locationId: widget.asset.locationId,
      entryId: widget.asset.galleryEntryId,
      onOpen: () => widget.onOpen(_controller.resolvePreview(widget.asset)),
      builder: (context, thumbnailKey, open) => SizedBox(
        width: widget.width,
        height: widget.height,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.contextMenu):
                _openKeyboardMenu,
            const SingleActivator(LogicalKeyboardKey.f10, shift: true):
                _openKeyboardMenu,
          },
          child: Focus(
            focusNode: _focusNode,
            onFocusChange: (value) => setState(() => _isFocused = value),
            child: MouseRegion(
              onEnter: (_) => setState(() => _isHovered = true),
              onExit: (_) => setState(() => _isHovered = false),
              child: GestureDetector(
                // Secondary-click handling must not compete with InkWell's primary action.
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onSecondaryTapDown: (details) {
                  final position = amePopupMenuAtGlobalPosition(
                    context: context,
                    globalPosition: details.globalPosition,
                  );
                  if (position != null) {
                    unawaited(_showContextMenu(position));
                  }
                },
                child: Semantics(
                  label: widget.asset.relativePath,
                  selected: widget.isSelected,
                  button: true,
                  child: Material(
                    color: colorScheme.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: widget.isSelected
                          ? BorderSide(color: colorScheme.primary, width: 3)
                          : BorderSide.none,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: open,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          KeyedSubtree(
                            key: thumbnailKey,
                            child: _buildPreview(context),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: LibraryViewerCardOverlays(
                              child: LibraryConflictLabel(
                                locationId: widget.asset.locationId,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: LibraryViewerCardOverlays(
                              child: LibraryPhotoTileActions(
                                locationId: widget.asset.locationId,
                                galleryGroup: widget.asset.galleryGroup,
                                isSelectionVisible: isSelectionVisible,
                                isSelected: widget.isSelected,
                                onToggleSelection: () =>
                                    widget.onToggleSelection(widget.asset),
                              ),
                            ),
                          ),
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

  Widget _buildPreview(BuildContext context) {
    return StreamBuilder<void>(
      stream: _previewChanges,
      builder: (context, _) {
        return _buildPreviewAsset(
          context,
          _controller.resolvePreview(widget.asset),
        );
      },
    );
  }

  Widget _buildPreviewAsset(BuildContext context, LibraryAsset asset) {
    if (_isRetrying) {
      return LibraryPreviewFeedback.retrying(locationId: asset.locationId);
    }
    return switch (asset.previewStatus) {
      LibraryPreviewStatus.pending => const SizedBox.expand(
        key: Key("library-preview-pending"),
      ),
      LibraryPreviewStatus.failed => LibraryPreviewFeedback.failed(
        locationId: asset.locationId,
        issueCode: asset.previewIssueCode,
        updateRequired:
            _isPreviewUpdateRequired ||
            asset.previewIssueCode == "preview_root_identity_unproven",
        onRetry: () => _startPreviewRetry(
          asset,
          previewEdge: _requestedPreviewEdge(context),
        ),
      ),
      LibraryPreviewStatus.ready => _buildReadyPreview(context, asset),
    };
  }

  Widget _buildReadyPreview(BuildContext context, LibraryAsset asset) {
    final size = _previewSize(context, asset);
    final cacheWidth = size.decodeWidth;
    final previewEdge = size.previewEdge;
    if (_isPreviewUpdateRequired) {
      return LibraryPreviewFeedback.failed(
        locationId: asset.locationId,
        updateRequired: true,
        onRetry: () => _startPreviewRetry(
          asset,
          cacheWidth: cacheWidth,
          previewEdge: previewEdge,
        ),
      );
    }
    return LibraryImageReveal(
      image: ResizeImage.resizeIfNeeded(
        cacheWidth,
        null,
        ref.read(libraryPreviewImagesProvider)(asset.previewPath),
      ),
      revealIdentity: LibraryPreviewSourceIdentity.fromAsset(asset),
      // Same-path repair must retire the failed image stream, even when it completes before
      // a frame replaces the Image widget with progress feedback.
      key: ValueKey(_retryGeneration),
      errorBuilder: (context, error, stackTrace) {
        _schedulePreviewRepair(asset, cacheWidth, previewEdge);
        if (_isRetrying) {
          return LibraryPreviewFeedback.retrying(locationId: asset.locationId);
        }
        return LibraryPreviewFeedback.failed(
          locationId: asset.locationId,
          updateRequired: _isPreviewUpdateRequired,
          onRetry: () => _startPreviewRetry(
            asset,
            cacheWidth: cacheWidth,
            previewEdge: previewEdge,
          ),
        );
      },
    );
  }

  int _requestedPreviewEdge(BuildContext context) => _previewSize(
    context,
    _controller.resolvePreview(widget.asset),
  ).previewEdge;

  LibraryCoverPreviewSize _previewSize(
    BuildContext context,
    LibraryAsset asset,
  ) {
    return libraryCoverPreviewSize(
      imageWidth: asset.width,
      imageHeight: asset.height,
      width: widget.width,
      height: widget.height,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
  }

  void _schedulePreviewRepair(
    LibraryAsset asset,
    int cacheWidth,
    int previewEdge,
  ) {
    final source = LibraryPreviewSourceIdentity.fromAsset(asset);
    if (_previewRepairSource == source || _isRetrying) {
      return;
    }
    _previewRepairSource = source;
    final retryGeneration = ++_retryGeneration;
    _isRetrying = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || retryGeneration != _retryGeneration) {
        return;
      }
      final current = _controller.resolvePreview(widget.asset);
      if (_previewRepairSource != source ||
          !source.isCompatibleWith(current) ||
          current.previewStatus != LibraryPreviewStatus.ready ||
          current.previewPath != asset.previewPath) {
        setState(() => _isRetrying = false);
        return;
      }
      unawaited(
        _retryPreview(
          asset,
          retryGeneration: retryGeneration,
          cacheWidth: cacheWidth,
          previewEdge: previewEdge,
        ),
      );
    });
  }

  void _startPreviewRetry(
    LibraryAsset asset, {
    int? cacheWidth,
    required int previewEdge,
  }) {
    if (_isRetrying) {
      return;
    }
    final retryGeneration = ++_retryGeneration;
    setState(() => _isRetrying = true);
    unawaited(
      _retryPreview(
        asset,
        retryGeneration: retryGeneration,
        cacheWidth: cacheWidth,
        previewEdge: previewEdge,
      ),
    );
  }

  Future<void> _retryPreview(
    LibraryAsset asset, {
    required int retryGeneration,
    int? cacheWidth,
    required int previewEdge,
  }) async {
    try {
      await _evictPreviewImage(asset, cacheWidth);
      if (!mounted || retryGeneration != _retryGeneration) {
        return;
      }
      final outcome = await _controller.retryPreview(
        asset,
        previewEdge: previewEdge,
      );
      if (!mounted || retryGeneration != _retryGeneration) {
        return;
      }
      if (outcome == LibraryPreviewRequestOutcome.ready) {
        // Another listener can resolve the old path while replacement is in flight.
        await _evictPreviewImage(asset, cacheWidth);
      }
      if (mounted && retryGeneration == _retryGeneration) {
        setState(() {
          _isPreviewUpdateRequired =
              outcome == LibraryPreviewRequestOutcome.updateRequired;
        });
      }
    } finally {
      if (mounted && retryGeneration == _retryGeneration) {
        setState(() => _isRetrying = false);
      }
    }
  }

  Future<void> _evictPreviewImage(LibraryAsset asset, int? cacheWidth) async {
    if (cacheWidth == null || asset.previewPath.isEmpty) {
      return;
    }
    final provider = ResizeImage.resizeIfNeeded(
      cacheWidth,
      null,
      ref.read(libraryPreviewImagesProvider)(asset.previewPath),
    );
    try {
      await provider.evict();
    } on Object {
      // Cache eviction is best-effort; the backend still owns validation.
    }
  }

  void _openKeyboardMenu() {
    final anchorContext = _focusNode.context;
    if (anchorContext == null) {
      return;
    }
    final position = amePopupMenuBelowAnchor(
      context: context,
      anchorContext: anchorContext,
    );
    if (position != null) {
      unawaited(_showContextMenu(position));
    }
  }

  Future<void> _showContextMenu(RelativeRect position) async {
    final asset = widget.asset;
    final target = LibraryOrganizationTarget.fromAsset(asset);
    final onOpen = widget.onOpen;
    final onInformation = widget.onViewInformation;
    final onCopyPath = widget.onCopyPath;
    final onReveal = widget.onRevealFile;
    final onFindRelated = widget.onFindRelated;
    await _contextMenu.open(
      context: context,
      ref: ref,
      position: position,
      target: target,
      groupKey: asset.galleryGroup?.key,
      fileName: asset.sourcePath.split(RegExp(r"[\\/]")).last,
      isCurrent: () =>
          mounted &&
          LibraryOrganizationTarget.fromAsset(widget.asset) == target &&
          widget.asset.galleryEntryId == asset.galleryEntryId,
      onOpen: () => onOpen(_controller.resolvePreview(asset)),
      onInformation: () => onInformation(asset),
      onCopyPath: () => onCopyPath(asset),
      onReveal: () => onReveal(asset),
      onFindRelated: onFindRelated == null ? null : () => onFindRelated(asset),
    );
  }
}
