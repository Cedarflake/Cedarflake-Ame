import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_photo_index_controller.dart";
import "../../application/library_quality_publication.dart";
import "../../application/library_quality_scope.dart";
import "../../domain/library_models.dart";
import "../../domain/library_photo_index.dart";
import "../coordination/library_metadata_filter_summary.dart";
import "library_gallery_message.dart";
import "library_gallery_viewport.dart";
import "library_photo_index_controls.dart";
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
    required this.onRefresh,
    super.key,
  });
  final LibraryGalleryViewport gallery;
  final LibraryPhotoIndexController index;
  final LibraryGalleryQuery query;
  final BigInt? revision;
  final bool locked;
  final ValueChanged<LibraryGalleryQuery> onChanged;
  final FollowQualityResults onRefresh;

  @override
  State<LibraryQualityPage> createState() => _LibraryQualityPageState();
}

class _LibraryQualityPageState extends State<LibraryQualityPage> {
  late LibraryQualityPublication _publication;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  void _connect() {
    _publication = LibraryQualityPublication(
      widget.index,
      (change, {required stillWanted}) =>
          widget.onRefresh(change, stillWanted: stillWanted),
    );
    _attach();
  }

  void _attach() {
    _publication.attach(
      scope: widget.query,
      canFollow: !widget.locked && widget.gallery.failure == null,
      revision: widget.revision,
    );
  }

  @override
  void didUpdateWidget(LibraryQualityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.index, widget.index)) {
      _publication.dispose();
      _connect();
    } else {
      _attach();
    }
  }

  void _choose(LibraryQualityIssue issue) {
    if (widget.locked) return;
    final next = _publication.choose(widget.query, issue);
    if (next != widget.query) widget.onChanged(next);
  }

  @override
  void dispose() {
    _publication.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _publication,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final progress = widget.index.status;
    final gallery = widget.gallery;
    final filter = widget.query.metadataFilter.quality;
    final current = filter?.issue ?? LibraryQualityScope.firstIssue(progress);
    final available = progress.completed > 0;
    final presenter = LibraryIndexPresentation(
      index: widget.index,
      labels: qualityLabels(context.l10n),
      ready: _publication.ready,
    );
    final pending =
        gallery.failure == null &&
        gallery.isEmpty &&
        (!_publication.ready ||
            gallery.isLoading ||
            (available && filter?.cursor == 0 && progress.cursor > 0));
    final body = gallery.isEmpty
        ? pending || gallery.failure != null
              ? const SizedBox.shrink()
              : _message(context, progress, current, presenter)
        : gallery.body;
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
      isEmpty: gallery.isEmpty,
      hasPublishedResults: gallery.hasPublishedResults,
      isLoading: gallery.isLoading || pending,
      showContentIndicator: pending,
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
    final counts = _publication.issueCounts;
    String categoryLabel(LibraryQualityIssue issue) {
      final label = qualityIssueLabel(strings, issue);
      return counts == null ? label : "$label (${counts[issue] ?? 0})";
    }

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
              label: Text(categoryLabel(issue)),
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
      _ when available => strings.qualityNone,
      _ when progress.active => strings.qualityRunning,
      _ => strings.qualityNotStarted,
    };
    final detail = available && current == LibraryQualityIssue.small
        ? strings.qualitySizeHint
        : null;
    final message = LibraryGalleryMessage(
      key: const Key("library-quality-message"),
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
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: message,
        ),
      ),
    );
  }
}
