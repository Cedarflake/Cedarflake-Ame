import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../domain/library_exact_duplicates.dart";
import "../../domain/library_models.dart";
import "../../domain/library_similar_review.dart";
import "../coordination/library_duplicate_workspace.dart";
import "library_duplicate_review_cards.dart";
import "library_duplicate_group_thumbnail.dart";
import "library_duplicate_review_grid.dart";
import "library_gallery_message.dart";
import "library_group_transition.dart";
import "library_similar_review_cards.dart";

class LibraryDuplicateResults extends StatelessWidget {
  const LibraryDuplicateResults({
    required this.workspace,
    required this.analyzing,
    required this.onOpen,
    required this.onPreferExact,
    required this.onLocations,
    super.key,
  });
  final LibraryDuplicateWorkspace workspace;
  final bool analyzing;
  final void Function(LibraryAsset asset, int index) onOpen;
  final ValueChanged<LibraryAsset?> onPreferExact;
  final ValueChanged<LibrarySimilarMember> onLocations;

  @override
  Widget build(BuildContext context) {
    if (workspace.itemCount == 0) {
      if (workspace.loading) return const SizedBox.shrink();
      final message = workspace.hasMembers
          ? context.l10n.duplicateLocationsChanged
          : switch (workspace.view) {
              LibraryDuplicateView.ignored => context.l10n.ignoredGroupsEmpty,
              LibraryDuplicateView.exact =>
                analyzing
                    ? context.l10n.duplicateWaitResults
                    : context.l10n.duplicateEmptyAfter,
              LibraryDuplicateView.similar =>
                analyzing
                    ? context.l10n.similarWaitResults
                    : context.l10n.similarEmpty,
            };
      return LibraryGalleryMessage(
        icon: Symbols.photo_library_rounded,
        title: message,
      );
    }
    return LibraryDuplicateReviewGrid(
      key: ValueKey(workspace.pageKey),
      itemCount: workspace.itemCount,
      singleColumn: workspace.hasMembers,
      selectable: workspace.hasMembers,
      memberActions: 3,
      onVisibleRange: workspace.ensureRange,
      assetAt: workspace.assetAt,
      itemBuilder: (context, index) {
        if (!workspace.hasMembers) {
          final entry = workspace.groupAt(index);
          if (entry == null) return const SizedBox.shrink();
          return LibraryGroupTransition.card(
            identity: entry.cleanupKey,
            onOpen: () => unawaited(workspace.openGroup(entry)),
            builder: (open) => switch (entry) {
              LibraryExactGroupEntry(:final group) => LibraryDuplicateGroupCard(
                entry: group,
                thumbnail: _groupThumbnail(entry),
                selected: workspace.cleanupSelection.contains(entry.cleanupKey),
                kindLabel: workspace.view == LibraryDuplicateView.ignored
                    ? context.l10n.duplicateGroups
                    : null,
                onOpen: open,
              ),
              LibrarySimilarGroupEntry(:final group) => LibrarySimilarGroupCard(
                key: ValueKey("similar-group-${group.id}"),
                group: group,
                thumbnail: _groupThumbnail(entry),
                selected: workspace.cleanupSelection.contains(entry.cleanupKey),
                onOpen: open,
              ),
            },
          );
        }
        if (workspace.isSimilar) {
          final member = workspace.similar.memberWindow.itemAt(index);
          if (member == null) return const SizedBox.shrink();
          final preferred = member.preferred;
          final canWrite = workspace.similar.canWrite;
          return LibrarySimilarMemberCard(
            member: member,
            preferred: preferred,
            selection: _selection(context.l10n, member.asset),
            onOpen: () => onOpen(member.asset, index),
            onPrefer:
                canWrite &&
                    (preferred ||
                        member.availability ==
                            LibraryDuplicateAvailability.local)
                ? () => unawaited(workspace.similar.prefer(member, !preferred))
                : null,
            onLocations: member.locationCount > 1
                ? () => onLocations(member)
                : null,
          );
        }
        final member = workspace.exact.memberWindow.itemAt(index);
        if (member == null) return const SizedBox.shrink();
        final preferred = workspace.exact.decision.prefers(member.asset);
        return LibraryDuplicateMemberCard(
          member: member,
          preferred: preferred,
          selection: _selection(context.l10n, member.asset),
          onOpen: () => onOpen(member.asset, index),
          onPrefer:
              !workspace.saving &&
                  !workspace.loading &&
                  (preferred ||
                      member.availability == LibraryDuplicateAvailability.local)
              ? () => onPreferExact(preferred ? null : member.asset)
              : null,
        );
      },
    );
  }

  Widget _selection(AppLocalizations strings, LibraryAsset asset) => Checkbox(
    key: ValueKey("compare-select-${asset.locationId}"),
    semanticLabel: strings.labelAndValue(
      strings.chooseComparison,
      asset.relativePath,
    ),
    value: workspace.isCompared(asset),
    onChanged: workspace.canCompare(asset)
        ? (_) => workspace.toggleComparison(asset)
        : null,
  );

  Widget? _groupThumbnail(LibraryReviewGroupEntry entry) {
    if (workspace.view == LibraryDuplicateView.ignored) return null;
    return LibraryDuplicateGroupThumbnail(
      key: ValueKey(entry.cleanupKey),
      asset: entry.representative,
      selected: workspace.cleanupSelection.contains(entry.cleanupKey),
      onPressed: () => workspace.cleanupSelection.toggle(entry.cleanupKey),
    );
  }
}
