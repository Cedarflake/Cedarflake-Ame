import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_menu.dart";
import "../../../../app/presentation/ame_menu_choice.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_places.dart";
import "../../domain/library_gallery_group.dart";
import "../../domain/library_models.dart";
import "../coordination/library_metadata_filter_summary.dart";
import "../coordination/library_search.dart";
import "library_rule_editor.dart";
import "library_quality_dialog.dart";
import "library_places_dialog.dart";
import "library_metadata_filter_sheet.dart";

sealed class _FilterAction {
  const _FilterAction();
}

enum _FilterChoice implements _FilterAction {
  descendants,
  folderOnly,
  merged,
  unrestrictedGroups,
  exactGroups,
  similarGroups,
  metadata,
  quality,
  places,
  saveRule,
  updateRule,
}

class _UpdateMetadata extends _FilterAction {
  const _UpdateMetadata(this.openingQuery, this.filter);

  final LibraryGalleryQuery openingQuery;
  final LibraryMetadataFilter filter;
}

class LibraryGalleryFilter extends StatefulWidget {
  const LibraryGalleryFilter({
    required this.query,
    required this.onChanged,
    this.search,
    this.canMergeDuplicates = true,
    this.qualityIndex,
    this.places,
    this.scopeLabel,
    super.key,
  });

  final LibraryGalleryQuery query;
  final LibrarySearch? search;
  final bool canMergeDuplicates;
  final LibraryPhotoIndexController? qualityIndex;
  final LibraryPlaces? places;
  final String? scopeLabel;
  final ValueChanged<LibraryGalleryQuery> onChanged;

  @override
  State<LibraryGalleryFilter> createState() => _LibraryGalleryFilterState();
}

class _LibraryGalleryFilterState extends State<LibraryGalleryFilter> {
  LibraryGalleryQuery get query => widget.query;

  // In the Places album the map owns the area, even when other filters are cleared.
  LibraryMetadataFilter get _editableFilter =>
      query.collection is LibraryPlacesCollection
      ? query.metadataFilter.copyWith(clearPlace: true)
      : query.metadataFilter;

  void _setMetadata(LibraryMetadataFilter filter) {
    final scoped = query.collection is LibraryPlacesCollection
        ? filter.copyWith(place: query.metadataFilter.place)
        : filter;
    if (scoped != query.metadataFilter) {
      widget.onChanged(query.copyWith(metadataFilter: scoped));
    }
  }

  Future<void> _editMetadata() async {
    final openingQuery = query;
    final filter = await showLibraryMetadataFilterSheet(
      context,
      _editableFilter,
    );
    if (!mounted || filter == null || query != openingQuery) return;
    _setMetadata(filter);
  }

  Future<void> _applyIndex(Future<LibraryMetadataFilter?> result) async {
    final opening = query;
    final filter = await result;
    if (mounted &&
        filter != null &&
        query == opening &&
        filter != query.metadataFilter) {
      _setMetadata(filter);
    }
  }

  Future<void> _saveRule({required bool update}) async {
    final search = widget.search;
    final criteria = search?.storable;
    if (search == null || criteria == null || search.readQuery() != query) {
      return;
    }
    final previous = switch (query.collection) {
      LibraryRuleCollection(:final album) when update => album,
      _ => null,
    };
    if (update && previous == null) return;
    final opening = query;
    final saved = await showLibraryRuleEditor(
      context,
      action: update ? LibraryRuleEdit.update : LibraryRuleEdit.create,
      criteria: criteria,
      previous: previous,
      scopeLabel: widget.scopeLabel,
    );
    if (!mounted || saved == null || !update || query != opening) return;
    await search.openRule(() async => criteria.open(saved));
  }

  @override
  Widget build(BuildContext context) {
    final summary = LibraryMetadataFilterSummary(_editableFilter);
    final conditions = summary.conditions(context.l10n);
    final active = _editableFilter.isActive;
    final canSave =
        widget.search?.storable != null && widget.search?.readQuery() == query;
    final canUpdate = canSave && query.collection is LibraryRuleCollection;
    return AmePopupMenuButton<_FilterAction>(
      labels: [
        context.l10n.showSubfolders,
        context.l10n.hideSubfolders,
        context.l10n.allPhotosFilter,
        context.l10n.duplicatesOnly,
        context.l10n.similarOnly,
        context.l10n.mergeDuplicates,
        if (widget.qualityIndex != null) context.l10n.qualityTitle,
        if (widget.places != null) context.l10n.placeTitle,
        context.l10n.moreFilters,
        if (canUpdate) context.l10n.ruleUpdate,
        if (canSave) context.l10n.ruleSave,
        if (active) context.l10n.clearFilters,
        for (final condition in conditions) condition.label,
      ],
      hasContentIcon: active,
      leadingIconWidth: AmeMenuMetrics.iconSize,
      items: [
        _choice(
          _FilterChoice.descendants,
          context.l10n.showSubfolders,
          query.includeDescendants,
          enabled: query.folderRelativePath != null,
        ),
        _choice(
          _FilterChoice.folderOnly,
          context.l10n.hideSubfolders,
          !query.includeDescendants,
          enabled: query.folderRelativePath != null,
        ),
        const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        _choice(
          _FilterChoice.unrestrictedGroups,
          context.l10n.allPhotosFilter,
          !query.hasGroupFilter,
        ),
        _choice(
          _FilterChoice.exactGroups,
          context.l10n.duplicatesOnly,
          query.groupFilter == LibraryGalleryGroupFilter.exact,
        ),
        _choice(
          _FilterChoice.similarGroups,
          context.l10n.similarOnly,
          query.groupFilter == LibraryGalleryGroupFilter.similar,
        ),
        const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        ameMenuChoice(
          value: _FilterChoice.merged,
          label: context.l10n.mergeDuplicates,
          isSelected:
              widget.canMergeDuplicates &&
              !query.hasGroupFilter &&
              query.foldsDuplicates,
          enabled: widget.canMergeDuplicates && !query.requiresMergedDuplicates,
          isToggle: true,
          indicatorWidth: AmeMenuMetrics.iconSize,
        ),
        const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
        if (widget.qualityIndex != null)
          PopupMenuItem(
            key: const Key("library-quality-filter"),
            value: _FilterChoice.quality,
            child: AmeMenuItemContent(
              icon: Symbols.center_focus_strong_rounded,
              label: context.l10n.qualityTitle,
            ),
          ),
        if (widget.places != null)
          PopupMenuItem(
            key: const Key("library-places-filter"),
            value: _FilterChoice.places,
            child: AmeMenuItemContent(
              icon: Symbols.map_rounded,
              label: context.l10n.placeTitle,
            ),
          ),
        PopupMenuItem(
          value: _FilterChoice.metadata,
          child: Padding(
            padding: EdgeInsets.only(
              left: AmeMenuMetrics.iconSize + AmeMenuMetrics.iconLabelGap,
            ),
            child: Text(context.l10n.moreFilters),
          ),
        ),
        if (active) ...[
          PopupMenuItem(
            value: _UpdateMetadata(query, const LibraryMetadataFilter()),
            child: Padding(
              padding: EdgeInsets.only(
                left: AmeMenuMetrics.iconSize + AmeMenuMetrics.iconLabelGap,
              ),
              child: Text(context.l10n.clearFilters),
            ),
          ),
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
          for (final condition in conditions)
            PopupMenuItem(
              value: _UpdateMetadata(query, condition.remaining.normalized),
              child: AmeTooltip(
                message: context.l10n.removeFilter(condition.label),
                child: Semantics(
                  label: context.l10n.removeFilter(condition.label),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          condition.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AmeMenuMetrics.iconLabelGap),
                      const Icon(Symbols.close_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ),
        ],
        if (canSave) ...[
          const PopupMenuDivider(height: AmeMenuMetrics.dividerHeight),
          if (canUpdate)
            PopupMenuItem(
              value: _FilterChoice.updateRule,
              child: AmeMenuItemContent(
                icon: Symbols.edit_rounded,
                label: context.l10n.ruleUpdate,
              ),
            ),
          PopupMenuItem(
            key: const Key("library-rule-save"),
            value: _FilterChoice.saveRule,
            child: AmeMenuItemContent(
              icon: Symbols.bookmark_add_rounded,
              label: context.l10n.ruleSave,
            ),
          ),
        ],
      ],
      onSelected: (action) => _select(context, action),
      builder: (context, openMenu) => AmeTooltip(
        message: active
            ? "${context.l10n.filter}\n${summary.description(context.l10n)}"
            : context.l10n.filter,
        child: IconButton(
          key: const Key("library-filter-menu"),
          onPressed: openMenu,
          icon: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.filter_list_rounded),
              Icon(Symbols.arrow_drop_down_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  void _select(BuildContext context, _FilterAction action) {
    if (!context.mounted) return;
    switch (action) {
      case _FilterChoice.saveRule:
        unawaited(_saveRule(update: false));
      case _FilterChoice.updateRule:
        unawaited(_saveRule(update: true));
      case _FilterChoice.quality:
        if (widget.qualityIndex case final index?) {
          unawaited(
            _applyIndex(
              showLibraryQuality(context, index, filter: query.metadataFilter),
            ),
          );
        }
      case _FilterChoice.places:
        if (widget.places case final places?) {
          unawaited(
            _applyIndex(
              showLibraryPlaces(context, places, filter: query.metadataFilter),
            ),
          );
        }
      case _FilterChoice.metadata:
        unawaited(_editMetadata());
      case _UpdateMetadata(:final openingQuery, :final filter):
        if (query == openingQuery) {
          _setMetadata(filter);
        }
      case final _FilterChoice choice:
        if (choice == _FilterChoice.merged && !widget.canMergeDuplicates) {
          return;
        }
        widget.onChanged(switch (choice) {
          _FilterChoice.descendants => query.copyWith(includeDescendants: true),
          _FilterChoice.folderOnly => query.copyWith(includeDescendants: false),
          _FilterChoice.merged => query.copyWith(
            duplicateMode: query.foldsDuplicates
                ? LibraryGalleryDuplicateMode.all
                : LibraryGalleryDuplicateMode.merged,
          ),
          _FilterChoice.unrestrictedGroups => query.copyWith(
            groupFilter: LibraryGalleryGroupFilter.unrestricted,
          ),
          _FilterChoice.exactGroups => query.copyWith(
            groupFilter: LibraryGalleryGroupFilter.exact,
          ),
          _FilterChoice.similarGroups => query.copyWith(
            groupFilter: LibraryGalleryGroupFilter.similar,
          ),
          _FilterChoice.quality ||
          _FilterChoice.places ||
          _FilterChoice.metadata ||
          _FilterChoice.saveRule ||
          _FilterChoice.updateRule => query,
        });
    }
  }

  PopupMenuEntry<_FilterAction> _choice(
    _FilterChoice choice,
    String label,
    bool selected, {
    bool enabled = true,
  }) => ameMenuChoice(
    value: choice,
    isSelected: selected,
    enabled: enabled,
    label: label,
    indicatorWidth: AmeMenuMetrics.iconSize,
  );
}
