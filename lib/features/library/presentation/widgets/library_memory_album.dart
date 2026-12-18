import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter/semantics.dart";
import "package:intl/intl.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../../application/library_catalog.dart";
import "../../application/library_memory_years.dart";
import "../../domain/library_models.dart";
import "../../domain/library_state.dart";
import "../coordination/library_slideshow.dart";
import "library_album_cover.dart";
import "library_gallery_loading_region.dart";
import "library_gallery_message.dart";
import "library_memory_controls.dart";
import "library_sidebar_content.dart";
import "library_workbench_metrics.dart";

typedef OpenMemoryYear =
    void Function(
      LibraryOnThisDayCollection year, {
      String? entryId,
      LibraryPlaybackOptions? playback,
    });

class LibraryMemoryAlbum extends StatelessWidget {
  const LibraryMemoryAlbum({
    required this.state,
    required this.collection,
    required this.onOpen,
    this.failure,
    super.key,
  });

  final LibraryState state;
  final LibraryOnThisDayCollection collection;
  final OpenMemoryYear onOpen;
  final Widget? failure;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final timeline = state.timeline;
    final today = DateTime.parse(collection.today);
    final years = timeline == null
        ? const <LibraryMemoryYear>[]
        : memoryYears(timeline);
    final isEmpty = years.isEmpty || timeline == null;
    final showEmpty = isEmpty && failure == null && !state.isRefreshingQuery;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showEmpty)
          Positioned.fill(
            child: Semantics(
              sortKey: const OrdinalSortKey(1),
              child: LibrarySidebarContent(
                alignment: Alignment.topCenter,
                child: LibraryGalleryMessage(
                  key: const Key("library-memory-empty"),
                  icon: Symbols.history_rounded,
                  title: strings.memoryEmpty,
                ),
              ),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              sortKey: const OrdinalSortKey(0),
              child: LibrarySidebarLeading(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LibraryWorkbenchMetrics.photoWallInset,
                    16,
                    24,
                    20,
                  ),
                  child: Text(
                    strings.onThisDay,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: ameFontWeightRegular,
                    ),
                  ),
                ),
              ),
            ),
            ?failure,
            Expanded(
              child: LibraryGalleryLoadingRegion(
                isLoading: state.isRefreshingQuery,
                showContentIndicator: years.isEmpty,
                child: isEmpty
                    ? const SizedBox.shrink()
                    : AmeScrollMotion(
                        child: ListView.builder(
                          key: PageStorageKey("memories-${collection.today}"),
                          primary: true,
                          padding: const EdgeInsets.fromLTRB(
                            LibraryWorkbenchMetrics.photoWallInset,
                            4,
                            24,
                            16,
                          ),
                          itemCount: years.length,
                          itemBuilder: (context, index) {
                            final year = years[index];
                            return _YearSection(
                              key: ValueKey(year.year),
                              request: LibraryMemoryCoverRequest(
                                year,
                                state,
                                timeline,
                              ),
                              day: DateTime(year.year, today.month, today.day),
                              elapsed: today.year - year.year,
                              scope: collection.forYear(year.year),
                              onOpen: onOpen,
                            );
                          },
                        ),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _YearSection extends StatelessWidget {
  const _YearSection({
    required this.request,
    required this.day,
    required this.elapsed,
    required this.scope,
    required this.onOpen,
    super.key,
  });

  final LibraryMemoryCoverRequest request;
  final DateTime day;
  final int elapsed;
  final LibraryOnThisDayCollection scope;
  final OpenMemoryYear onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = context.l10n;
    final date = DateFormat.yMMMMd(strings.localeName).format(day);
    final count = request.year.count;
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.start,
            spacing: 12,
            overflowSpacing: 6,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.memoryYearsAgo(elapsed),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      height: 24 / 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "$date · ${strings.photoCount(count)}",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (count > 1)
                    FilledButton.tonalIcon(
                      key: ValueKey("memory-recap-${day.year}"),
                      icon: const Icon(Symbols.history_rounded),
                      label: Text(strings.memoryLookBack),
                      onPressed: () async {
                        final playback = await chooseMemoryPlayback(context);
                        if (playback != null && context.mounted) {
                          onOpen(scope, playback: playback);
                        }
                      },
                    ),
                  TextButton(
                    key: ValueKey("memory-all-${day.year}"),
                    onPressed: () => onOpen(scope),
                    child: Text(strings.memoryViewYear),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, space) => SizedBox(
              height: (space.maxWidth * .45).clamp(240.0, 480.0).toDouble(),
              child: _MemoryCollage(
                key: ValueKey((
                  request.queryId,
                  request.revision,
                  request.year,
                )),
                request: request,
                onTap: (photo) => onOpen(scope, entryId: photo.galleryEntryId),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoryCollage extends ConsumerStatefulWidget {
  const _MemoryCollage({required this.request, required this.onTap, super.key});

  final LibraryMemoryCoverRequest request;
  final ValueChanged<LibraryAsset> onTap;

  @override
  ConsumerState<_MemoryCollage> createState() => _MemoryCollageState();
}

class _MemoryCollageState extends ConsumerState<_MemoryCollage> {
  Future<List<LibraryAsset>>? _read;

  @override
  Widget build(BuildContext context) {
    final retained = widget.request.retained;
    if (retained != null) return _photos(retained);
    return FutureBuilder(
      future: _read ??= widget.request.load(ref.read(libraryCatalogProvider)),
      builder: (context, result) {
        if (result.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _read = null),
              icon: const Icon(Symbols.refresh_rounded),
              label: Text(context.l10n.retry),
            ),
          );
        }
        if (result.data case final photos?) return _photos(photos);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Theme.of(context).colorScheme.surfaceContainer,
          ),
        );
      },
    );
  }

  Widget _photos(List<LibraryAsset> photos) {
    Widget tile(int index) {
      final asset = photos[index];
      return Semantics(
        label: context.l10n.photoPosition(index + 1, widget.request.year.count),
        button: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LibraryAlbumCover(
              asset,
              fit: photos.length == 1 ? BoxFit.contain : BoxFit.cover,
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey("memory-photo-${asset.galleryEntryId}"),
                onTap: () => widget.onTap(asset),
              ),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Expanded(flex: photos.length == 3 ? 2 : 1, child: tile(0)),
          if (photos.length == 2) Expanded(child: tile(1)),
          if (photos.length == 3)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Expanded(child: tile(1)),
                  Expanded(child: tile(2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
