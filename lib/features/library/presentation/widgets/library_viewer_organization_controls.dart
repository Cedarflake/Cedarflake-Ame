import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_classification_review.dart";
import "../../application/library_classification_settings.dart";
import "../../application/library_organization_actions.dart";
import "../../application/library_operation_notice.dart";
import "../../application/library_file_operations.dart";
import "../../domain/library_organization.dart";
import "../../domain/library_models.dart";
import "../coordination/library_organization_mode.dart";
import "library_album_viewer_action.dart";
import "library_favorite_button.dart";
import "library_organization_feedback.dart";
import "library_review_actions.dart";
import "library_review_mode_notice.dart";
import "library_viewer_classification.dart";
import "library_delete_file_button.dart";
import "library_file_feedback.dart";
import "library_viewer_copy_scope.dart";
import "library_viewer_open_actions.dart";

class LibraryViewerOrganizationControls extends ConsumerWidget {
  const LibraryViewerOrganizationControls({
    required this.target,
    required this.mode,
    required this.query,
    super.key,
  });
  final LibraryOrganizationTarget target;
  final LibraryOrganizationMode mode;
  final LibraryGalleryQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = mode.current;
    final organization = ref.watch(
      libraryOrganizationInspectionProvider(target),
    );
    final categories = ref.watch(libraryClassificationSettingsProvider).value;
    final classification = categories?.visibleCategories.isNotEmpty == true
        ? ref.watch(libraryClassificationItemProvider(target))
        : null;
    final needsRetry =
        organization.hasError || classification?.hasError == true;
    final retrying =
        (organization.hasError && organization.isLoading) ||
        (classification?.hasError == true && classification?.isLoading == true);
    final retryLabel = retrying
        ? context.l10n.readingPhotoStatus
        : context.l10n.rereadPhotoStatus;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LibraryFavoriteButton(target: target, enabled: !mode.busy),
        if (!mode.isActive)
          LibraryAlbumViewerAction(target: target)
        else if (entry != null && entry.target == target)
          LibraryReviewActions(mode: mode, entry: entry),
        LibraryViewerClassification(target: target),
        LibraryDeleteFileButton(
          target: target,
          enabled: !mode.busy,
          buttonKey: const Key("viewer-delete-file"),
        ),
        if (needsRetry)
          AmeTooltip(
            message: retryLabel,
            child: IconButton(
              key: const Key("viewer-reload-state"),
              onPressed: retrying || mode.busy
                  ? null
                  : () {
                      if (organization.hasError) {
                        ref.invalidate(
                          libraryOrganizationInspectionProvider(target),
                        );
                      }
                      if (classification?.hasError == true) {
                        ref.invalidate(
                          libraryClassificationItemProvider(target),
                        );
                      }
                    },
              icon: Icon(Symbols.refresh_rounded, semanticLabel: retryLabel),
            ),
          ),
      ],
    );
  }
}

class LibraryViewerOrganizationNotice extends ConsumerWidget {
  const LibraryViewerOrganizationNotice({required this.mode, super.key});
  final LibraryOrganizationMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = LibraryViewerCopyScope.maybeOf(context);
    final open = LibraryViewerOpenActions.maybeOf(context);
    ref.listen(libraryViewerOperationNoticeProvider, (_, next) {
      final failedAt = open?.failedAt;
      if (next != null &&
          failedAt != null &&
          !next.occurredAt.isBefore(failedAt)) {
        open!.dismissFailure();
      }
      final previousCopy = copy?.notification;
      if (next != null &&
          previousCopy != null &&
          !next.occurredAt.isBefore(previousCopy.occurredAt)) {
        copy!.dismiss(previousCopy.id);
      }
    });
    ref.listen(libraryFileActionsProvider.select((value) => value.busy), (
      _,
      busy,
    ) {
      if (busy) open?.dismissFailure();
      final notification = copy?.notification;
      if (busy && notification != null) {
        copy!.dismiss(notification.id);
      }
    });
    final notice = ref.watch(libraryViewerOperationNoticeProvider);
    final files = ref.watch(libraryFileActionsProvider);
    if (files.busy) {
      return LibraryFileFeedback(activity: files, viewer: true);
    }
    final saving = ref.watch(libraryOrganizationActionsProvider).saving;
    if (mode.isActive && mode.problem != null) {
      return LibraryReviewModeNotice(mode: mode, enabled: !saving);
    }
    final latest = latestLibraryOperationNotice(notice, copy?.notification);
    if (open?.notice != null &&
        (latest == null || !open!.failedAt!.isBefore(latest.occurredAt))) {
      return open!.notice!;
    }
    if (copy?.notice != null && identical(latest, copy?.notification)) {
      return copy!.notice!;
    }
    if (notice != null) {
      return LibraryOrganizationFeedback(notification: notice);
    }
    return files.progress != null
        ? LibraryFileFeedback(activity: files, viewer: true)
        : const SizedBox.shrink();
  }
}
