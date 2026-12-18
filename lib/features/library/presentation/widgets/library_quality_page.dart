import "dart:async";

import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_quality_scope.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../coordination/library_metadata_filter_summary.dart";
import "library_gallery_message.dart";
import "library_gallery_viewport.dart";
import "library_photo_index_controls.dart";
import "library_sidebar_content.dart";
import "library_workbench_metrics.dart";

/// Keep file selection, preview and keyboard actions on the shared photo wall.
class LibraryQualityPage extends StatefulWidget {
  const LibraryQualityPage({
    required this.gallery,
    required this.index,
    required this.query,
    required this.revision,
    required this.locked,
    required this.onChanged,
    super.key,
  });
  final LibraryGalleryViewport gallery;
  final LibraryPhotoIndexController index;
  final LibraryGalleryQuery query;
  final BigInt? revision;
  final bool locked;
  final ValueChanged<LibraryGalleryQuery> onChanged;

  @override
  State<LibraryQualityPage> createState() => _LibraryQualityPageState();
}

class _LibraryQualityPageState extends State<LibraryQualityPage> {
  Timer? _publish;
  Timer? _recount;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    widget.index.addListener(_observe);
    _read();
  }

  Future<void> _read() async {
    final current = widget.index;
    await current.inspect();
    if (!mounted || !identical(widget.index, current)) return;
    setState(() => _ready = true);
    _schedule();
  }

  @override
  void didUpdateWidget(LibraryQualityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.index, widget.index)) {
      oldWidget.index.removeListener(_observe);
      widget.index.addListener(_observe);
      _ready = false;
      _publish?.cancel();
      _recount?.cancel();
      _read();
    } else if (widget.revision != null &&
        oldWidget.revision != widget.revision &&
        !widget.index.automatic) {
      _recount?.cancel();
      _recount = Timer(const Duration(milliseconds: 350), _read);
    }
    if (oldWidget.locked && !widget.locked) _schedule();
  }

  void _observe() {
    if (!mounted) return;
    setState(() {});
    _schedule();
  }

  void _schedule() {
    final progress = widget.index.status;
    final filter = widget.query.metadataFilter.quality;
    if (!_ready ||
        widget.locked ||
        filter == null ||
        filter.cursor == progress.cursor ||
        progress.stage == LibraryIndexStage.failed) {
      return;
    }
    // Do not replace a selection or an open preview to follow an active scan.
    if (progress.active && filter.cursor != 0 && _publish?.isActive == true) {
      return;
    }
    _publish?.cancel();
    _publish = Timer(
      progress.active && filter.cursor != 0
          ? const Duration(seconds: 2)
          : Duration.zero,
      () {
        if (!mounted || widget.locked || !_ready) return;
        final selected = widget.query.metadataFilter.quality;
        final latest = widget.index.status;
        if (latest.stage == LibraryIndexStage.failed ||
            selected == null ||
            selected.cursor == latest.cursor) {
          return;
        }
        _choose(
          selected.cursor == 0
              ? LibraryQualityScope.firstIssue(latest)
              : selected.issue,
        );
      },
    );
  }

  void _choose(LibraryQualityIssue issue) {
    if (widget.locked) return;
    final next = LibraryQualityScope.choose(
      widget.query,
      issue,
      widget.index.status.cursor,
    );
    if (next != widget.query) widget.onChanged(next);
  }

  @override
  void dispose() {
    _publish?.cancel();
    _recount?.cancel();
    widget.index.removeListener(_observe);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.index.status;
    final gallery = widget.gallery;
    final filter = widget.query.metadataFilter.quality;
    final current = filter?.issue ?? LibraryQualityScope.firstIssue(progress);
    final available = progress.completed > 0;
    final presenter = LibraryIndexPresentation(
      index: widget.index,
      labels: qualityLabels(context.l10n),
      ready: _ready,
    );
    final pending =
        gallery.isEmpty &&
        (!_ready ||
            gallery.isLoading ||
            (available && filter?.cursor == 0 && progress.cursor > 0));
    Widget body = gallery.body;
    if (gallery.isEmpty) {
      body = pending || gallery.failure != null
          ? const SizedBox.shrink()
          : _message(context, progress, current, presenter);
    }
    return LibraryGalleryViewport(
      key: const Key("quality-page"),
      header: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          gallery.header,
          if (available) _categories(context, progress, current, presenter),
        ],
      ),
      failure: gallery.failure,
      notice: gallery.notice,
      loadingDelay: gallery.loadingDelay,
      isEmpty: false,
      hasPublishedResults: gallery.hasPublishedResults,
      isLoading: gallery.isLoading || pending,
      showContentIndicator: pending && gallery.failure == null,
      body: body,
    );
  }

  Widget _categories(
    BuildContext context,
    LibraryIndexProgress progress,
    LibraryQualityIssue current,
    LibraryIndexPresentation presenter,
  ) {
    final strings = context.l10n;
    final failed = progress.stage == LibraryIndexStage.failed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LibraryWorkbenchMetrics.galleryHeadingInset,
        0,
        20,
        16,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final issue in LibraryQualityIssue.values)
            ChoiceChip(
              key: ValueKey("quality-page-${issue.name}"),
              label: Text(
                "${qualityIssueLabel(strings, issue)} (${progress.qualityCounts[issue] ?? 0})",
              ),
              selected: current == issue,
              showCheckmark: false,
              onSelected: widget.locked ? null : (_) => _choose(issue),
            ),
          if (failed) ...[
            Text(strings.qualityFailure),
            ...presenter.actions(context),
          ] else if (progress.active)
            Text(
              progress.stage == LibraryIndexStage.waiting
                  ? strings.photoTextWaiting
                  : strings.qualityProgress(progress.completed, progress.total),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else if (progress.skipped > 0)
            Text(
              strings.qualitySkipped(progress.skipped),
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _message(
    BuildContext context,
    LibraryIndexProgress progress,
    LibraryQualityIssue current,
    LibraryIndexPresentation presenter,
  ) {
    final strings = context.l10n;
    final failed = progress.stage == LibraryIndexStage.failed;
    final available = progress.completed > 0;
    final showControls =
        !available &&
        (progress.stage != LibraryIndexStage.finished || progress.skipped > 0);
    final title = switch (progress.stage) {
      LibraryIndexStage.failed when !available => strings.qualityFailure,
      LibraryIndexStage.finished => strings.qualityNone,
      _ when available => strings.qualityNone,
      _ when progress.active => strings.qualityRunning,
      _ => strings.qualityNotStarted,
    };
    final detail = available && current == LibraryQualityIssue.small
        ? strings.qualitySizeHint
        : null;
    final message = LibraryGalleryMessage(
      icon: Symbols.center_focus_strong_rounded,
      title: title,
      detail: detail,
      action: showControls
          ? Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                if (!failed)
                  DefaultTextStyle.merge(
                    textAlign: TextAlign.center,
                    child: presenter.progress(context),
                  ),
                ...presenter.actions(context),
              ],
            )
          : null,
    );
    return LibrarySidebarContent(
      alignment: Alignment.topCenter,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: message,
          ),
        ),
      ),
    );
  }
}
