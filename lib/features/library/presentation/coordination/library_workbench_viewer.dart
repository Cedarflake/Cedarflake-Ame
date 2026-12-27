import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../../../app/messages/ame_message.dart";
import "../../application/library_places.dart";
import "../../application/library_platform_actions.dart";
import "../../domain/library_models.dart";
import "../widgets/library_asset_information_sheet.dart";
import "library_gallery_geometry.dart";
import "library_organization_mode.dart";
import "library_slideshow.dart";
import "library_viewer_session.dart";
import "library_workbench_notifications.dart";

/// Coordinates gallery and review entry with the existing viewer session.
/// Closing a viewer also retires the gallery rail's previous semantics tree.
class LibraryWorkbenchViewer {
  LibraryWorkbenchViewer({
    required this.ref,
    required this.session,
    required this.review,
    required this.geometry,
    required this.feedback,
  });

  final WidgetRef ref;
  final LibraryViewerSession session;
  final LibraryOrganizationMode review;
  final LibraryGalleryGeometry geometry;
  final LibraryWorkbenchNotifications feedback;
  int _timelineGeneration = 0;

  int get timelineGeneration => _timelineGeneration;
  bool get isOpen => session.assetId != null;

  void open(LibraryAsset asset, {LibraryPlaybackOptions? playback}) {
    if (review.busy) return;
    geometry.scrollController.stopWheelMotion();
    review.open(asset);
    session.open(asset, slideshow: playback);
  }

  Future<void> navigate(LibraryViewerDirection direction) async {
    if (await session.navigate(direction) && session.retainedAsset != null) {
      review.adoptDisplayedAsset(session.retainedAsset!);
    }
  }

  void close() {
    review.closeCurrent();
    _timelineGeneration += 1;
    session.close();
  }

  void reload() {
    session.reloadSource();
    if (session.retainedAsset case final asset?) {
      review.adoptDisplayedAsset(asset);
    }
  }

  Future<void> showInformation(LibraryAsset asset) =>
      showLibraryAssetInformation(
        ref.context,
        asset,
        places: ref.read(libraryPlacesProvider),
      );

  Future<void> copyPath(LibraryAsset asset) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .copyText(asset.displayPath);
      if (ref.context.mounted) {
        feedback.success(AmeLabel.filePathCopied);
      }
    } on Object catch (error) {
      if (ref.context.mounted) {
        feedback.failure(AmeLabel.copyPathFailed, error);
      }
    }
  }

  Future<void> reveal(LibraryAsset asset) async {
    try {
      await ref
          .read(libraryPlatformActionsProvider)
          .revealFile(asset.sourcePath);
    } on Object catch (error) {
      if (ref.context.mounted) {
        feedback.failure(AmeLabel.openInExplorerFailed, error);
      }
    }
  }
}
