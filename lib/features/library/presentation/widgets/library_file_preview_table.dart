import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../coordination/library_file_preview.dart";
import "library_path_text.dart";

class LibraryFilePreviewTable extends StatefulWidget {
  const LibraryFilePreviewTable({
    required this.preview,
    required this.wide,
    super.key,
  });

  static const double preferredWidth = 496;
  final LibraryFilePreview preview;
  final bool wide;

  @override
  State<LibraryFilePreviewTable> createState() =>
      _LibraryFilePreviewTableState();
}

class _LibraryFilePreviewTableState extends State<LibraryFilePreviewTable> {
  final _scroll = AmeScrollController(keepScrollOffset: false);

  double _rowHeight = 36;
  @override
  void initState() {
    super.initState();
    _scroll.addListener(_rememberRow);
  }

  void _rememberRow() {
    if (_scroll.hasClients && _scroll.positions.length == 1) {
      final viewport = _scroll.position;
      if (viewport.hasPixels && viewport.hasViewportDimension) {
        widget.preview.visibleRange(
          (viewport.pixels / _rowHeight).floor(),
          ((viewport.pixels + viewport.viewportDimension) / _rowHeight).ceil() -
              1,
        );
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    final soft = theme.colorScheme.onSurfaceVariant;
    final label = theme.textTheme.labelLarge?.copyWith(color: soft);
    final preview = widget.preview;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final rowHeight = 34.0 * scale.clamp(1.0, 3.0);
    _rowHeight = rowHeight;
    final height = MediaQuery.sizeOf(context).height;
    final maxRows = ((height - (widget.wide ? 300 : 475)) / rowHeight)
        .floor()
        .clamp(3, 6);
    final total = preview.count;
    final numbered = total > maxRows;
    final numberWidth = (14 + total.toString().length * 8) * scale;
    final compact =
        !widget.wide && (scale > 1.5 || MediaQuery.sizeOf(context).width < 460);

    Widget pair({Widget? original, Widget? result, int? index}) => Row(
      children: [
        if (numbered && !compact)
          SizedBox(
            width: numberWidth,
            child: Text(
              index != null ? "${index + 1}" : "#",
              style: theme.textTheme.bodySmall?.copyWith(color: soft),
            ),
          ),
        if (!compact) ...[
          Expanded(flex: 4, child: original ?? const SizedBox.shrink()),
          SizedBox(
            width: 32,
            child: index == null
                ? null
                : Icon(Symbols.arrow_forward_rounded, size: 16, color: soft),
          ),
        ],
        Expanded(
          flex: preview.rename ? 7 : 8,
          child: result ?? const SizedBox.shrink(),
        ),
      ],
    );
    Widget cell(String value, {String? source}) => AmeTooltip(
      message: source ?? value,
      child: SelectableText(
        value,
        maxLines: 1,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: source != null ? soft : null,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            end: 16,
            top: 12,
            bottom: 8,
          ),
          child: pair(
            original: Text(strings.filePartsOriginal, style: label),
            result: Text(
              preview.rename ? strings.filePartsResult : strings.filePartsPath,
              style: label,
            ),
          ),
        ),
        SizedBox(
          // Intrinsic sizing must stop before the lazy viewport. The column
          // supplies the actual width during layout.
          width: LibraryFilePreviewTable.preferredWidth,
          height: rowHeight * total.clamp(1, maxRows),
          child: AmeLoadingContent(
            isLoading: preview.pending,
            semanticsLabel: strings.readingPhotos,
            child: AmeScrollMotion(
              controller: _scroll,
              child: ListView.builder(
                key: const Key("file-preview-list"),
                controller: _scroll,
                primary: false,
                itemExtent: rowHeight,
                itemCount: total,
                padding: const EdgeInsetsDirectional.only(end: 16),
                itemBuilder: (context, index) {
                  final item = preview.at(index);
                  if (item == null) {
                    preview.show(index);
                    return const SizedBox.shrink();
                  }
                  final value = compact
                      ? "${item.original} → ${item.destination}"
                      : item.destination;
                  return pair(
                    index: index,
                    original: cell(
                      item.original,
                      source: displayLibraryPath(item.sourcePath),
                    ),
                    result: cell(value),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          strings.fileTemplateConflict,
          style: theme.textTheme.bodySmall?.copyWith(color: soft),
        ),
      ],
    );
  }
}
