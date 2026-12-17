import "package:material_ui/material_ui.dart";
import "package:flutter/semantics.dart";

import "../../../../app/presentation/ame_progress.dart";
import "library_gallery_loading_region.dart";
import "library_sidebar_content.dart";

class LibraryGalleryViewport extends StatelessWidget {
  const LibraryGalleryViewport({
    required this.header,
    required this.body,
    required this.isEmpty,
    required this.isLoading,
    required this.hasPublishedResults,
    this.showContentIndicator,
    this.failure,
    this.notice,
    this.loadingDelay = ameProgressDelay,
    super.key,
  });

  final Widget header;
  final Widget body;
  final Widget? failure;
  final Widget? notice;
  final bool isEmpty;
  final bool isLoading;
  final bool hasPublishedResults;
  final bool? showContentIndicator;
  final Duration loadingDelay;

  Widget get contentWithoutHeader => _viewport(null);

  @override
  Widget build(BuildContext context) => _viewport(header);

  Widget _viewport(Widget? heading) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (isEmpty && (!isLoading || hasPublishedResults))
          Positioned.fill(
            child: Semantics(
              sortKey: const OrdinalSortKey(1),
              child: LibrarySidebarContent(
                alignment: Alignment.topCenter,
                child: body,
              ),
            ),
          ),
        Column(
          children: [
            if (heading != null)
              Semantics(sortKey: const OrdinalSortKey(0), child: heading),
            ?failure,
            Expanded(
              child: LibraryGalleryLoadingRegion(
                isLoading: isLoading,
                showContentIndicator:
                    showContentIndicator ?? (isEmpty && !hasPublishedResults),
                delay: loadingDelay,
                child: Stack(
                  fit: StackFit.expand,
                  children: [if (!isEmpty) body, ?notice],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
