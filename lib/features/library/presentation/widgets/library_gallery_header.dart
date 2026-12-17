import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_action_theme.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_menu_choice.dart";
import "../../../../app/presentation/ame_motion.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../domain/library_gallery_group.dart";
import "../../domain/library_models.dart";
import "../gallery_view_options.dart";
import "library_gallery_header_actions.dart";
import "library_sidebar_content.dart";
import "library_workbench_metrics.dart";
import "library_file_history.dart";

enum LibraryHeadingLayout {
  standard,
  compact,
  titleOnly;

  static LibraryHeadingLayout forPeople(LibraryGalleryQuery query) {
    final filtered =
        query.searchText.isNotEmpty ||
        query.metadataFilter.isActive ||
        query.rootId != null ||
        query.semanticResults != null ||
        query.hasGroupFilter;
    return filtered ? compact : titleOnly;
  }
}

class LibraryGalleryHeader extends StatelessWidget {
  const LibraryGalleryHeader({
    required this.galleryTitle,
    this.onBack,
    this.headingLayout = LibraryHeadingLayout.standard,
    this.filter,
    this.selectionToolbar,
    this.reviewScope,
    this.reviewToolbar,
    this.reviewCounts,
    this.semanticSummary,
    this.semanticNotice,
    this.isReviewing = false,
    this.onExitReview,
    required this.totalItems,
    this.hasPublishedResults = true,
    this.resultOpacity = const AlwaysStoppedAnimation(1),
    this.groupFilter = LibraryGalleryGroupFilter.unrestricted,
    this.mergedItems,
    required this.selectedCount,
    required this.isSelecting,
    required this.layoutShape,
    required this.thumbnailSize,
    required this.sortKey,
    required this.sortDirection,
    required this.onBeginSelection,
    required this.onCancelSelection,
    required this.onSelectAll,
    required this.onLayoutShapeChanged,
    required this.onThumbnailSizeChanged,
    required this.onSortKeyChanged,
    required this.onSortDirectionChanged,
    super.key,
  });

  final String galleryTitle;
  final VoidCallback? onBack;
  final LibraryHeadingLayout headingLayout;
  final Widget? filter;
  final Widget? selectionToolbar;
  final Widget? reviewScope;
  final Widget? reviewToolbar;
  final LibraryOrganizationCounts? reviewCounts;
  final String? semanticSummary;
  final String? semanticNotice;
  final bool isReviewing;
  final VoidCallback? onExitReview;
  final int totalItems;
  final bool hasPublishedResults;
  final Animation<double> resultOpacity;
  final LibraryGalleryGroupFilter groupFilter;
  final int? mergedItems;
  final int selectedCount;
  final bool isSelecting;
  final GalleryLayoutShape layoutShape;
  final GalleryThumbnailSize thumbnailSize;
  final LibraryGallerySortKey sortKey;
  final LibraryGallerySortDirection sortDirection;
  final VoidCallback? onBeginSelection;
  final VoidCallback onCancelSelection;
  final VoidCallback? onSelectAll;
  final ValueChanged<GalleryLayoutShape> onLayoutShapeChanged;
  final ValueChanged<GalleryThumbnailSize> onThumbnailSizeChanged;
  final ValueChanged<LibraryGallerySortKey> onSortKeyChanged;
  final ValueChanged<LibraryGallerySortDirection> onSortDirectionChanged;

  @override
  Widget build(BuildContext context) {
    final title = isSelecting
        ? context.l10n.selectedItems(selectedCount)
        : reviewScope != null
        ? context.l10n.organizationMode
        : galleryTitle;
    var subtitle = switch (groupFilter) {
      LibraryGalleryGroupFilter.exact => context.l10n.duplicateGroupCount(
        totalItems,
      ),
      LibraryGalleryGroupFilter.similar => context.l10n.similarGroupCount(
        totalItems,
      ),
      LibraryGalleryGroupFilter.unrestricted => context.l10n.photoCount(
        totalItems,
      ),
    };
    if (mergedItems case final count? when count != totalItems) {
      subtitle = context.l10n.deduplicatedCount(subtitle, count);
    }
    if (semanticNotice case final notice?) subtitle = "$subtitle · $notice";
    if (reviewCounts case final counts?) {
      subtitle = context.l10n.organizationCounts(
        counts.total,
        counts.organized,
        counts.pending,
        counts.ignored,
      );
    } else if (isSelecting) {
      subtitle = galleryTitle;
    }
    final compact = headingLayout != LibraryHeadingLayout.standard;
    final includeSummary =
        headingLayout != LibraryHeadingLayout.titleOnly ||
        isSelecting ||
        mergedItems != null && mergedItems != totalItems;
    return SizedBox(
      key: const Key("library-gallery-header"),
      width: double.infinity,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: compact ? 72 : 104),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            onBack == null && !compact
                ? LibraryWorkbenchMetrics.galleryHeadingInset
                : LibraryWorkbenchMetrics.photoWallInset,
            compact ? 2 : 18,
            20,
            compact ? 0 : 16,
          ),
          child: Builder(
            builder: (context) {
              final titleText = Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    key: const Key("library-gallery-title"),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: ameFontWeightRegular,
                    ),
                  ),
                  ?reviewScope,
                ],
              );
              final summary = LibrarySidebarLeading(
                child: AmeScrollMotion(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: AmeTooltip(
                      message: semanticSummary ?? subtitle,
                      child: Text(
                        subtitle,
                        key: const Key("library-summary"),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              final titleBlock = LibrarySidebarLeading(child: titleText);
              final toolbar = isSelecting
                  ? selectionToolbar ??
                        _SelectionToolbar(onCancel: onCancelSelection)
                  : _BrowsingToolbar(
                      onBack: onBack,
                      filter: filter,
                      relevanceOrder: semanticSummary != null,
                      isReviewing: isReviewing,
                      onExitReview: onExitReview,
                      layoutShape: layoutShape,
                      thumbnailSize: thumbnailSize,
                      sortKey: sortKey,
                      sortDirection: sortDirection,
                      onBeginSelection: onBeginSelection,
                      onSelectAll: onSelectAll,
                      onLayoutShapeChanged: onLayoutShapeChanged,
                      onThumbnailSizeChanged: onThumbnailSizeChanged,
                      onSortKeyChanged: onSortKeyChanged,
                      onSortDirectionChanged: onSortDirectionChanged,
                    );
              return LibraryGalleryHeaderActions(
                title: titleBlock,
                summary: !includeSummary
                    ? const SizedBox.shrink()
                    : Visibility(
                        visible: hasPublishedResults,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: FadeTransition(
                          opacity: resultOpacity,
                          child: summary,
                        ),
                      ),
                primary: AmeContentResize(
                  alignment: AlignmentDirectional.centerEnd,
                  child: toolbar,
                ),
                secondary: reviewToolbar,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BrowsingToolbar extends StatelessWidget {
  const _BrowsingToolbar({
    required this.onBack,
    this.filter,
    required this.relevanceOrder,
    required this.isReviewing,
    this.onExitReview,
    required this.layoutShape,
    required this.thumbnailSize,
    required this.sortKey,
    required this.sortDirection,
    required this.onBeginSelection,
    required this.onSelectAll,
    required this.onLayoutShapeChanged,
    required this.onThumbnailSizeChanged,
    required this.onSortKeyChanged,
    required this.onSortDirectionChanged,
  });

  final Widget? filter;
  final VoidCallback? onBack;
  final bool relevanceOrder;
  final bool isReviewing;
  final VoidCallback? onExitReview;
  final GalleryLayoutShape layoutShape;
  final GalleryThumbnailSize thumbnailSize;
  final LibraryGallerySortKey sortKey;
  final LibraryGallerySortDirection sortDirection;
  final VoidCallback? onBeginSelection;
  final VoidCallback? onSelectAll;
  final ValueChanged<GalleryLayoutShape> onLayoutShapeChanged;
  final ValueChanged<GalleryThumbnailSize> onThumbnailSizeChanged;
  final ValueChanged<LibraryGallerySortKey> onSortKeyChanged;
  final ValueChanged<LibraryGallerySortDirection> onSortDirectionChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key("library-browsing-toolbar"),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onBack != null)
          TextButton.icon(
            key: const Key("library-album-back"),
            onPressed: onBack,
            icon: const Icon(Symbols.arrow_back_rounded),
            label: Text(context.l10n.back),
          ),
        TextButton.icon(
          key: const Key("library-select-button"),
          onPressed: onBeginSelection,
          icon: const Icon(Symbols.check_box_rounded),
          label: Text(context.l10n.choose),
        ),
        if (!relevanceOrder)
          _SortMenu(
            isReviewing: isReviewing,
            sortKey: sortKey,
            direction: sortDirection,
            onSortKeyChanged: onSortKeyChanged,
            onDirectionChanged: onSortDirectionChanged,
          ),
        ?filter,
        _LayoutMenu(
          shape: layoutShape,
          size: thumbnailSize,
          onShapeChanged: onLayoutShapeChanged,
          onSizeChanged: onThumbnailSizeChanged,
        ),
        _MoreMenu(
          onSelectAll: onSelectAll,
          onExitReview: isReviewing ? onExitReview : null,
        ),
      ],
    );
  }
}

class _SelectionToolbar extends StatelessWidget {
  const _SelectionToolbar({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AmeActionTheme.toolbar(
      key: const Key("library-selection-toolbar"),
      actions: [
        TextButton.icon(
          key: const Key("library-cancel-selection"),
          onPressed: onCancel,
          icon: const Icon(Symbols.close_rounded),
          label: Text(context.l10n.cancel),
        ),
      ],
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({
    required this.isReviewing,
    required this.sortKey,
    required this.direction,
    required this.onSortKeyChanged,
    required this.onDirectionChanged,
  });

  final bool isReviewing;
  final LibraryGallerySortKey sortKey;
  final LibraryGallerySortDirection direction;
  final ValueChanged<LibraryGallerySortKey> onSortKeyChanged;
  final ValueChanged<LibraryGallerySortDirection> onDirectionChanged;

  @override
  Widget build(BuildContext context) {
    return AmePopupMenuButton<_SortMenuAction>(
      labels: [
        context.l10n.captureDate,
        context.l10n.createdDate,
        context.l10n.modifiedDate,
        context.l10n.fileName,
        if (isReviewing) context.l10n.newestAddedFirst,
        context.l10n.ascending,
        context.l10n.descending,
      ],
      leadingIconWidth: AmeMenuMetrics.selectionIndicatorSlotWidth,
      items: [
        ameMenuChoice(
          value: _SortMenuAction.captureTime,
          label: context.l10n.captureDate,
          icon: Symbols.calendar_month_rounded,
          isSelected: sortKey == LibraryGallerySortKey.captureTime,
        ),
        ameMenuChoice(
          value: _SortMenuAction.createdTime,
          label: context.l10n.createdDate,
          icon: Symbols.create_new_folder_rounded,
          isSelected: sortKey == LibraryGallerySortKey.createdTime,
        ),
        ameMenuChoice(
          value: _SortMenuAction.modifiedTime,
          label: context.l10n.modifiedDate,
          icon: Symbols.edit_calendar_rounded,
          isSelected: sortKey == LibraryGallerySortKey.modifiedTime,
        ),
        ameMenuChoice(
          value: _SortMenuAction.fileName,
          label: context.l10n.fileName,
          icon: Symbols.text_fields_rounded,
          isSelected: sortKey == LibraryGallerySortKey.fileName,
        ),
        if (isReviewing)
          ameMenuChoice(
            value: _SortMenuAction.libraryAdmission,
            label: context.l10n.newestAddedFirst,
            icon: Symbols.new_releases_rounded,
            isSelected: sortKey == LibraryGallerySortKey.libraryAdmission,
          ),
        if (sortKey != LibraryGallerySortKey.libraryAdmission) ...[
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
          ameMenuChoice(
            value: _SortMenuAction.ascending,
            label: context.l10n.ascending,
            icon: Symbols.arrow_upward_rounded,
            isSelected: direction == LibraryGallerySortDirection.ascending,
          ),
          ameMenuChoice(
            value: _SortMenuAction.descending,
            label: context.l10n.descending,
            icon: Symbols.arrow_downward_rounded,
            isSelected: direction == LibraryGallerySortDirection.descending,
          ),
        ],
      ],
      onSelected: (action) {
        switch (action) {
          case _SortMenuAction.captureTime:
            onSortKeyChanged(LibraryGallerySortKey.captureTime);
          case _SortMenuAction.createdTime:
            onSortKeyChanged(LibraryGallerySortKey.createdTime);
          case _SortMenuAction.modifiedTime:
            onSortKeyChanged(LibraryGallerySortKey.modifiedTime);
          case _SortMenuAction.fileName:
            onSortKeyChanged(LibraryGallerySortKey.fileName);
          case _SortMenuAction.libraryAdmission:
            onSortKeyChanged(LibraryGallerySortKey.libraryAdmission);
          case _SortMenuAction.ascending:
            onDirectionChanged(LibraryGallerySortDirection.ascending);
          case _SortMenuAction.descending:
            onDirectionChanged(LibraryGallerySortDirection.descending);
        }
      },
      builder: (context, openMenu) => AmeTooltip(
        message: context.l10n.sort,
        child: IconButton(
          key: const Key("library-sort-menu"),
          onPressed: openMenu,
          icon: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.swap_vert_rounded),
              Icon(Symbols.arrow_drop_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _LayoutMenu extends StatelessWidget {
  const _LayoutMenu({
    required this.shape,
    required this.size,
    required this.onShapeChanged,
    required this.onSizeChanged,
  });

  final GalleryLayoutShape shape;
  final GalleryThumbnailSize size;
  final ValueChanged<GalleryLayoutShape> onShapeChanged;
  final ValueChanged<GalleryThumbnailSize> onSizeChanged;

  @override
  Widget build(BuildContext context) {
    return AmePopupMenuButton<_LayoutMenuAction>(
      labels: [
        context.l10n.equalHeight,
        context.l10n.square,
        context.l10n.sizeSmall,
        context.l10n.sizeMediumLong,
        context.l10n.sizeLarge,
      ],
      leadingIconWidth: AmeMenuMetrics.selectionIndicatorSlotWidth,
      items: [
        ameMenuChoice(
          value: _LayoutMenuAction.equalHeight,
          label: context.l10n.equalHeight,
          icon: Symbols.view_quilt_rounded,
          isSelected: shape == GalleryLayoutShape.equalHeight,
        ),
        ameMenuChoice(
          value: _LayoutMenuAction.square,
          label: context.l10n.square,
          icon: Symbols.grid_view_rounded,
          isSelected: shape == GalleryLayoutShape.square,
        ),
        const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        ameMenuChoice(
          value: _LayoutMenuAction.small,
          label: context.l10n.sizeSmall,
          icon: Symbols.grid_4x4_rounded,
          isSelected: size == GalleryThumbnailSize.small,
        ),
        ameMenuChoice(
          value: _LayoutMenuAction.medium,
          label: context.l10n.sizeMediumLong,
          icon: Symbols.grid_view_rounded,
          isSelected: size == GalleryThumbnailSize.medium,
        ),
        ameMenuChoice(
          value: _LayoutMenuAction.large,
          label: context.l10n.sizeLarge,
          icon: Symbols.crop_square_rounded,
          isSelected: size == GalleryThumbnailSize.large,
        ),
      ],
      onSelected: (action) {
        switch (action) {
          case _LayoutMenuAction.equalHeight:
            onShapeChanged(GalleryLayoutShape.equalHeight);
          case _LayoutMenuAction.square:
            onShapeChanged(GalleryLayoutShape.square);
          case _LayoutMenuAction.small:
            onSizeChanged(GalleryThumbnailSize.small);
          case _LayoutMenuAction.medium:
            onSizeChanged(GalleryThumbnailSize.medium);
          case _LayoutMenuAction.large:
            onSizeChanged(GalleryThumbnailSize.large);
        }
      },
      builder: (context, openMenu) => AmeTooltip(
        message: context.l10n.layout,
        child: IconButton(
          key: const Key("library-layout-menu"),
          onPressed: openMenu,
          icon: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.grid_view_rounded),
              Icon(Symbols.arrow_drop_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.onSelectAll, this.onExitReview});

  final VoidCallback? onSelectAll;
  final VoidCallback? onExitReview;

  @override
  Widget build(BuildContext context) {
    final reviewLabel = context.l10n.exitOrganization;
    return AmePopupMenuButton<_MoreMenuAction>(
      labels: [
        context.l10n.selectAll,
        context.l10n.fileOperationHistory,
        if (onExitReview != null) reviewLabel,
      ],
      shortcuts: const ["Ctrl+A"],
      viewportRightMargin: AmeMenuMetrics.viewportPadding,
      items: [
        PopupMenuItem(
          value: _MoreMenuAction.selectAll,
          enabled: onSelectAll != null,
          child: AmeMenuItemContent(
            icon: Symbols.select_all_rounded,
            label: context.l10n.selectAll,
            shortcut: "Ctrl+A",
          ),
        ),
        PopupMenuItem(
          value: _MoreMenuAction.fileHistory,
          child: AmeMenuItemContent(
            icon: Symbols.history_rounded,
            label: context.l10n.fileOperationHistory,
          ),
        ),
        if (onExitReview != null)
          PopupMenuItem(
            value: _MoreMenuAction.exitReview,
            child: AmeMenuItemContent(
              icon: Symbols.close_rounded,
              label: reviewLabel,
            ),
          ),
      ],
      onSelected: (action) {
        switch (action) {
          case _MoreMenuAction.selectAll:
            onSelectAll?.call();
          case _MoreMenuAction.exitReview:
            onExitReview?.call();
          case _MoreMenuAction.fileHistory:
            showLibraryFileHistory(context);
        }
      },
      builder: (context, openMenu) => AmeTooltip(
        message: context.l10n.more,
        child: IconButton(
          key: const Key("library-more-menu"),
          onPressed: openMenu,
          icon: const Icon(Symbols.more_horiz_rounded),
        ),
      ),
    );
  }
}

enum _SortMenuAction {
  libraryAdmission,
  captureTime,
  createdTime,
  modifiedTime,
  fileName,
  ascending,
  descending,
}

enum _LayoutMenuAction { equalHeight, square, small, medium, large }

enum _MoreMenuAction { selectAll, exitReview, fileHistory }
