import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../coordination/library_photo_text_selection.dart";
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
            void drag(Offset end) {
              final rect = Rect.fromPoints(_start ?? end, end).inflate(0.5);
              setState(() => _drag = rect);
              text.select({
                for (final (i, box) in boxes.indexed)
                  if (box.overlaps(rect)) i,
              });
            }

            void finish() => setState(() {
              _start = null;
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
                    } else if (!next.add(i)) {
                      next.remove(i);
                    }
                    text.select(next);
                  },
                  onPanDown: (details) => _start = details.localPosition,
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
                            !text.active || text.selection.contains(i),
                            text.active ? colors.primary : colors.tertiary,
                          ),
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
    required this.onManage,
    super.key,
  });
  final LibraryPhotoTextSelection text;
  final VoidCallback onManage;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return ListenableBuilder(
      listenable: text,
      builder: (context, _) {
        final label = switch (text.notice) {
          LibraryTextNotice.reading => strings.photoTextRead,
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
            if (text.notice == LibraryTextNotice.failed)
              TextButton(
                onPressed: onManage,
                child: Text(strings.photoTextManage),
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
