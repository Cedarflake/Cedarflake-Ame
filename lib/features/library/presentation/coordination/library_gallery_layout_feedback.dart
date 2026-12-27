import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";

import "../../domain/library_state.dart";
import "../widgets/library_gallery_layout.dart";
import "../widgets/library_virtual_gallery_geometry.dart";
import "library_gallery_prepend_compensation.dart";

/// Keeps displayed metrics and the associated virtual window together. Only the
/// rail listens for updated metrics. The wall itself produced that geometry.
class LibraryGalleryLayoutFeedback {
  LibraryGalleryLayoutFeedback({
    required this.scrollController,
    required this.readState,
    required this.readPrevious,
  });

  final ScrollController scrollController;
  final LibraryState Function() readState;
  final Future<bool> Function() readPrevious;
  final _snapshot = ValueNotifier<LibraryGalleryLayoutFrame?>(null);
  LibraryGalleryPrependCompensation? _prepend;
  bool _disposed = false;

  ValueListenable<LibraryGalleryLayoutFrame?> get snapshot => _snapshot;
  bool get _restoring => _prepend?.isActive ?? false;

  void retirePrepend() => _prepend?.retire();

  void reset() {
    retirePrepend();
    _snapshot.value = null;
  }

  Future<void> loadPreviousForViewer() async {
    if (_disposed) return;
    if (scrollController.hasClients && !_restoring) {
      await loadPrevious();
      return;
    }
    await readPrevious();
  }

  Future<void> loadPrevious() async {
    if (_disposed || _restoring || !scrollController.hasClients) return;
    final position = scrollController.position;
    final previousSnapshot = _snapshot.value;
    final compensation = LibraryGalleryPrependCompensation.capture(
      position: position,
      metrics: previousSnapshot?.metrics,
      geometry: previousSnapshot?.virtualGeometry,
      revision: previousSnapshot?.catalogRevision,
    );
    _prepend = compensation;
    try {
      final didLoad = await readPrevious();
      if (!didLoad || _disposed || !compensation.isActive) {
        return;
      }
      await Future<void>.delayed(Duration.zero);
      await WidgetsBinding.instance.endOfFrame;
      if (_disposed || !compensation.isActive || !scrollController.hasClients) {
        return;
      }
      final nextPosition = scrollController.position;
      final nextSnapshot = _snapshot.value;
      if (nextSnapshot == null) {
        return;
      }
      final target = compensation.resolve(
        position: nextPosition,
        metrics: nextSnapshot.metrics,
        geometry: nextSnapshot.virtualGeometry,
        revision: nextSnapshot.catalogRevision,
      );
      if (target != null && (target - nextPosition.pixels).abs() > 0.01) {
        nextPosition.jumpTo(target);
      }
    } finally {
      compensation.retire();
      if (identical(_prepend, compensation)) {
        _prepend = null;
      }
    }
  }

  void accept(
    LibraryGalleryLayoutMetrics metrics,
    LibraryVirtualGalleryGeometry geometry, {
    required bool transitioning,
    required int? anchorItemIndex,
  }) {
    if (_disposed) return;
    final state = readState();
    if (state.windowStartItemOffset != geometry.windowStartItemOffset ||
        state.assets.length != geometry.loadedItemCount ||
        state.queryId != geometry.queryId) {
      return;
    }
    final previous = _snapshot.value;
    if (previous != null &&
        previous.matches(state) &&
        previous.metrics.hasSameGeometry(metrics) &&
        (metrics.isQueryWide ||
            previous.virtualGeometry.hasSameGeometry(geometry))) {
      return;
    }
    final next = LibraryGalleryLayoutFrame(
      metrics: metrics,
      virtualGeometry: geometry,
      catalogRevision: state.catalogRevision,
    );
    _snapshot.value = next;
    if (transitioning ||
        metrics.isQueryWide ||
        _restoring ||
        previous == null ||
        !scrollController.hasClients) {
      return;
    }
    final position = scrollController.position;
    final target = next.offsetAfter(
      previous,
      pixels: position.pixels,
      anchorItemIndex: anchorItemIndex,
    );
    final bounded = target
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((position.pixels - bounded).abs() >= 0.5) {
      position.jumpTo(bounded);
    }
  }

  void dispose() {
    _disposed = true;
    retirePrepend();
    _snapshot.dispose();
  }
}

class LibraryGalleryLayoutFrame {
  const LibraryGalleryLayoutFrame({
    required this.metrics,
    required this.virtualGeometry,
    required this.catalogRevision,
  });

  final LibraryGalleryLayoutMetrics metrics;
  final LibraryVirtualGalleryGeometry virtualGeometry;
  final BigInt? catalogRevision;

  bool matches(LibraryState state) {
    if (virtualGeometry.queryId != state.queryId ||
        catalogRevision != state.catalogRevision) {
      return false;
    }
    if (metrics.isQueryWide) {
      return virtualGeometry.totalItemCount ==
          (state.timeline?.totalItems ?? state.assets.length);
    }
    return virtualGeometry.windowStartItemOffset ==
            state.windowStartItemOffset &&
        virtualGeometry.loadedItemCount == state.assets.length;
  }

  double? _offsetOf(int? index) {
    if (index == null) return null;
    final offset = metrics.offsetForGlobalItemIndex(index);
    if (offset == null) return null;
    return metrics.isQueryWide
        ? offset
        : offset + virtualGeometry.leadingExtent;
  }

  double offsetAfter(
    LibraryGalleryLayoutFrame previous, {
    required double pixels,
    required int? anchorItemIndex,
  }) {
    final oldAnchor = previous._offsetOf(anchorItemIndex);
    final nextAnchor = _offsetOf(anchorItemIndex);
    if (oldAnchor != null && nextAnchor != null) {
      return pixels + nextAnchor - oldAnchor;
    }
    final value = previous.virtualGeometry.valueForScrollOffset(pixels);
    return virtualGeometry.scrollOffsetForValue(value);
  }
}
