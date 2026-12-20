import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../widgets/library_file_history.dart";
import "../widgets/library_gallery_message.dart";
import "../widgets/library_gallery_viewport.dart";
import "../widgets/library_sidebar_content.dart";
import "../widgets/library_workbench_metrics.dart";

class LibraryFileHistoryPage extends StatelessWidget {
  const LibraryFileHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => LibraryFileHistory(
    builder: (context, parts) {
      const inset = LibraryWorkbenchMetrics.galleryHeadingInset;
      return LibraryGalleryViewport(
        key: const Key("library-file-history-page"),
        isEmpty: parts.body == null,
        isLoading: false,
        hasPublishedResults: true,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(inset, 24, inset, 12),
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.start,
            spacing: 16,
            overflowSpacing: 8,
            children: [
              LibrarySidebarLeading(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.fileOperationHistory,
                        key: const Key("library-file-history-title"),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: ameFontWeightRegular),
                      ),
                    ),
                    parts.progress,
                  ],
                ),
              ),
              Wrap(
                key: const Key("library-file-history-actions"),
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  ?parts.recycleBin,
                  ...parts.navigation,
                  parts.selector,
                ],
              ),
            ],
          ),
        ),
        body: parts.body == null
            ? LibraryGalleryMessage(
                key: Key(
                  parts.reports
                      ? "library-file-export-empty"
                      : "library-file-history-empty",
                ),
                icon: parts.reports
                    ? Symbols.description_rounded
                    : Symbols.history_rounded,
                title: parts.emptyMessage,
              )
            : LibrarySidebarContent(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(inset, 0, inset, 16),
                  child: parts.body,
                ),
              ),
      );
    },
  );
}
