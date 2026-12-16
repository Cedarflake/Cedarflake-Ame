import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../coordination/library_photo_text_selection.dart";
import "../coordination/library_photo_text_geometry.dart";
import "library_viewer_toolbar.dart";

class LibraryPhotoTextLayer extends StatefulWidget {
  const LibraryPhotoTextLayer({
    required this.text,
    required this.imageSize,
    super.key,
  });
  final LibraryPhotoTextSelection text;
  final Size imageSize;

  @override
  State<LibraryPhotoTextLayer> createState() => _LayerState();
}

class _LayerState extends State<LibraryPhotoTextLayer> {
  Offset? _start;
  Rect? _drag;
  int _row = -1;
  LibraryTextGeometry? _geometry;
  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    return ListenableBuilder(
      listenable: text,
      builder: (context, _) {
        if (text.lines.isEmpty ||
            (!text.active && text.matches.isEmpty) ||
            widget.imageSize.isEmpty) {
          return const SizedBox.shrink();
        }
        final colors = Theme.of(context).colorScheme;
        return LayoutBuilder(
          builder: (context, size) {
            final image = Alignment.center.inscribe(
              applyBoxFit(
                BoxFit.contain,
                widget.imageSize,
                size.biggest,
              ).destination,
              Offset.zero & size.biggest,
            );
            final boxes = [
              for (final line in text.lines)
                Rect.fromLTRB(
                  image.left + line.left * image.width,
                  image.top + line.top * image.height,
                  image.left + line.right * image.width,
                  image.top + line.bottom * image.height,
                ),
            ];
            void start(Offset point) {
              _start = point;
              _row = boxes.indexWhere((box) => box.contains(point));
              _geometry = null;
            }

            void drag(Offset end) {
              final origin = _start;
              if (origin == null) return;
              final rect = Rect.fromPoints(origin, end).inflate(0.5);
              final rows = {
                for (final (i, box) in boxes.indexed)
                  if (box.overlaps(rect)) i,
              };
              if (rows.length == 1 && rows.first == _row) {
                final line = text.lines[_row];
                final box = boxes[_row];
                final geometry = _geometry ??= LibraryTextGeometry(line);
                double at(Offset point) => line.vertical
                    ? (point.dy - box.top) / box.height
                    : (point.dx - box.left) / box.width;
                if (_drag != null) setState(() => _drag = null);
                text.selectSpan(geometry.range(_row, at(origin), at(end)));
                return;
              }
              setState(() => _drag = rect);
              text.select(rows);
            }

            Rect fragment(LibraryTextSpan range) {
              final box = boxes[range.row];
              if (text.lines[range.row].vertical) {
                return Rect.fromLTRB(
                  box.left,
                  box.top + box.height * range.from,
                  box.right,
                  box.top + box.height * range.to,
                );
              }
              return Rect.fromLTRB(
                box.left + box.width * range.from,
                box.top,
                box.left + box.width * range.to,
                box.bottom,
              );
            }

            void finish() => setState(() {
              _start = null;
              _geometry = null;
              _drag = null;
            });

            Widget highlight(Rect box, bool selected, Color color) =>
                Positioned.fromRect(
                  rect: box,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: color,
                        width: selected ? 1.8 : 1,
                      ),
                      color: color.withValues(alpha: selected ? 0.3 : 0.08),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
            return IgnorePointer(
              ignoring: !text.active,
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: GestureDetector(
                  key: const Key("viewer-photo-text-layer"),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (event) {
                    final i = boxes.indexWhere(
                      (r) => r.contains(event.localPosition),
                    );
                    final next = {...text.selection};
                    if (i < 0) {
                      next.clear();
                    } else if (text.span?.row == i) {
                      next.add(i);
                    } else if (!next.add(i)) {
                      next.remove(i);
                    }
                    text.select(next);
                  },
                  onPanDown: (details) => start(details.localPosition),
                  onPanStart: (details) => drag(details.localPosition),
                  onPanUpdate: (details) => drag(details.localPosition),
                  onPanEnd: (_) => finish(),
                  onPanCancel: finish,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final (i, box) in boxes.indexed)
                        if (text.active || text.matches.contains(i))
                          highlight(
                            box,
                            !text.active ||
                                (text.span == null &&
                                    text.selection.contains(i)),
                            text.active ? colors.primary : colors.tertiary,
                          ),
                      if (text.span case final value? when text.active)
                        highlight(fragment(value), true, colors.primary),
                      if (_drag case final rect? when text.active)
                        highlight(rect, false, colors.primary),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class LibraryPhotoTextActions extends StatelessWidget {
  const LibraryPhotoTextActions({
    required this.text,
    required this.onRetry,
    super.key,
  });
  final LibraryPhotoTextSelection text;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: text,
      builder: (context, _) {
        final label = switch (text.notice) {
          LibraryTextNotice.reading => switch (text.downloadProgress) {
            final progress? => strings.photoTextDownloading(progress),
            null => strings.photoTextRead,
          },
          LibraryTextNotice.download => strings.photoTextAction,
          LibraryTextNotice.select => strings.photoTextSelect,
          LibraryTextNotice.copied => strings.photoTextCopied,
          LibraryTextNotice.copyError => strings.photoTextCopyFailed,
          LibraryTextNotice.empty => strings.photoTextNone,
          LibraryTextNotice.failed => strings.photoTextUnavailable,
        };
        return Row(
          children: [
            LibraryViewerToolbarButton(
              id: "close-photo-text",
              label: strings.close,
              icon: Symbols.close_rounded,
              onPressed: text.leave,
            ),
            if (text.canCopy)
              TextButton.icon(
                key: const Key("copy-photo-text"),
                onPressed: text.copy,
                icon: const Icon(Symbols.content_copy_rounded),
                label: Text(
                  text.selection.isEmpty
                      ? strings.photoTextCopyAll
                      : strings.photoTextCopySelection,
                ),
              ),
            if (text.installing ||
                text.notice == LibraryTextNotice.failed ||
                (text.notice == LibraryTextNotice.download &&
                    ModalRoute.isCurrentOf(context) != false))
              TextButton(
                onPressed: onRetry,
                child: Text(
                  text.installing
                      ? strings.viewModelProgress
                      : text.notice == LibraryTextNotice.download
                      ? strings.downloadModel
                      : strings.retry,
                ),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
