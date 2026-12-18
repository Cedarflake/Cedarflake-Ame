import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../application/library_index_pages.dart";
import "../../application/library_people.dart";
import "../../domain/library_gallery_collection.dart";
import "../../domain/library_people.dart";
import "../../domain/library_photo_index.dart";
import "library_album_cover.dart";
import "library_person_editor.dart";
import "library_photo_index_controls.dart";
import "library_gallery_message.dart";
import "library_sidebar_content.dart";

class LibraryPeopleAlbum extends ConsumerStatefulWidget {
  const LibraryPeopleAlbum({
    required this.people,
    required this.collection,
    required this.header,
    required this.gallery,
    required this.failure,
    required this.onSelect,
    required this.selecting,
    super.key,
  });
  final LibraryPeople people;
  final LibraryPeopleScope collection;
  final Widget header;
  final Widget gallery;
  final Widget? failure;
  final ValueChanged<LibraryPersonCollection> onSelect;
  final bool selecting;

  @override
  ConsumerState<LibraryPeopleAlbum> createState() => _PeopleAlbumState();
}

class _PeopleAlbumState extends ConsumerState<LibraryPeopleAlbum> {
  int? get _selected => switch (widget.collection) {
    LibraryPersonCollection(:final personId) => personId,
    _ => null,
  };

  late LibraryIndexPages<LibraryPeoplePage> _pages;
  LibraryIndexPages<LibraryPeoplePage> _connect() => LibraryIndexPages(
    index: widget.people.index,
    load: widget.people.page,
    waitForCursor: false,
    isEmpty: (page) => page.people.isEmpty,
    onPage: (previous, page, _) {
      if (previous?.people.isNotEmpty != true &&
          _selected == null &&
          page.people.isNotEmpty) {
        _open(page.people.first);
      }
    },
  )..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void initState() {
    super.initState();
    _pages = _connect();
  }

  @override
  void didUpdateWidget(LibraryPeopleAlbum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.people != oldWidget.people) {
      _pages.dispose();
      _pages = _connect();
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _edit(LibraryPerson person) async {
    final pages = _pages;
    final erased = pages.index.erased;
    final updated = await showDialog<LibraryPerson>(
      context: context,
      builder: (_) => LibraryPersonEditor(widget.people, person),
    );
    if (!mounted ||
        pages != _pages ||
        erased != pages.index.erased ||
        updated == null) {
      return;
    }
    ref.read(libraryPersonHeadingProvider.notifier).renamed(updated);
    await _pages.reload();
  }

  void _open(LibraryPerson person) {
    if (widget.selecting) return;
    ref.read(libraryPersonHeadingProvider.notifier).show(person);
    widget.onSelect(
      LibraryPersonCollection(personId: person.id, cursor: _pages.cursor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final status = _pages.index.status;
    final page = _pages.page;
    final presentation = LibraryIndexPresentation(
      index: _pages.index,
      ready: _pages.ready,
      hasRetainedData: page?.hasRecords == true,
      labels: (
        id: "people",
        intro: _pages.index.bundled
            ? strings.peopleLocalIntro
            : strings.peopleIntro,
        prepare: strings.peoplePreparing,
        start: strings.peopleStart,
        startIcon: Symbols.people_rounded,
        stopping: strings.peopleStopping,
        progress: strings.qualityProgress,
      ),
    );
    final error = status.stage == LibraryIndexStage.failed
        ? strings.peopleFailure
        : _pages.failed
        ? strings.peopleListFailure
        : null;
    final actions = [
      ...presentation.actions(context),
      if (_pages.failed)
        TextButton.icon(
          onPressed: () => _pages.reload(),
          icon: const Icon(Symbols.refresh_rounded),
          label: Text(strings.retry),
        ),
    ];
    final hasRows =
        page != null && (page.people.isNotEmpty || _pages.offset > 0);
    if (!hasRows && _selected == null) {
      return LibrarySidebarContent(
        alignment: Alignment.topCenter,
        child: LibraryGalleryMessage(
          icon: Symbols.people_rounded,
          title:
              error ??
              (_pages.ready &&
                      !_pages.reading &&
                      !status.active &&
                      (_pages.index.enabled || page?.hasRecords == true)
                  ? strings.peopleMissing
                  : strings.peopleTitle),
          action: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              if (!_pages.ready || _pages.reading)
                const AmeCircularProgress()
              else if (error == null && presentation.showProgress)
                DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  child: presentation.progress(context),
                ),
              if (actions.isNotEmpty) Wrap(spacing: 8, children: actions),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Visibility(
          visible: _selected != null,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: widget.header,
        ),
        if (hasRows)
          LibrarySidebarLeading(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _strip(page),
            ),
          ),
        if (error != null || actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [if (error != null) Text(error), ...actions],
            ),
          ),
        Expanded(
          child: _selected != null
              ? widget.gallery
              : widget.failure ?? const Center(child: AmeCircularProgress()),
        ),
      ],
    );
  }

  Widget _strip(LibraryPeoplePage page) {
    final strings = context.l10n;
    final next = page.nextOffset;
    final scale = MediaQuery.textScalerOf(context);
    final height = 76 + scale.scale(40);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          if (_pages.hasPrevious)
            IconButton(
              tooltip: strings.previousPage,
              onPressed: _pages.reading || widget.selecting
                  ? null
                  : () => _pages.previous(),
              icon: const Icon(Symbols.chevron_left_rounded),
            ),
          Expanded(
            child: AmeScrollMotion(
              key: ValueKey(_pages.offset),
              scrollDirection: Axis.horizontal,
              child: ListView.builder(
                key: const Key("person-list"),
                scrollDirection: Axis.horizontal,
                primary: true,
                padding: const EdgeInsets.only(bottom: 8),
                itemExtent: math.max(96, scale.scale(84)),
                itemCount: page.people.length,
                itemBuilder: (context, i) {
                  final person = page.people[i];
                  return _PersonAvatar(
                    key: ValueKey("person-${person.id}"),
                    person: person,
                    selected: person.id == _selected,
                    onTap: widget.selecting || _pages.reading
                        ? null
                        : () => _open(person),
                    onEdit: widget.selecting || _pages.reading
                        ? null
                        : () => _edit(person),
                  );
                },
              ),
            ),
          ),
          if (next != null)
            IconButton(
              tooltip: strings.nextPage,
              onPressed: _pages.reading || widget.selecting
                  ? null
                  : () => _pages.next(next),
              icon: const Icon(Symbols.chevron_right_rounded),
            ),
        ],
      ),
    );
  }
}

class _PersonAvatar extends StatelessWidget {
  const _PersonAvatar({
    required this.person,
    required this.selected,
    required this.onTap,
    required this.onEdit,
    super.key,
  });
  final LibraryPerson person;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = person.name.isEmpty ? context.l10n.personUnnamed : person.name;
    return Semantics(
      selected: selected,
      button: true,
      child: AmeTooltip(
        message: name,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 80,
                    height: 60,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? colors.primary
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: SizedBox.square(
                              dimension: 48,
                              child: LibraryAlbumCover.person(person),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: AmeTooltip(
                            message: context.l10n.personEdit,
                            child: IconButton(
                              key: ValueKey("person-edit-${person.id}"),
                              onPressed: onEdit,
                              style: IconButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                minimumSize: const Size.square(28),
                                fixedSize: const Size.square(28),
                                backgroundColor: colors.surfaceContainerHigh,
                                foregroundColor: colors.onSurfaceVariant,
                                side: BorderSide(
                                  color: colors.surface,
                                  width: 2,
                                ),
                              ),
                              icon: const Icon(Symbols.edit_rounded, size: 15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: selected ? colors.primary : null,
                    ),
                  ),
                  Text(
                    context.l10n.photoCount(person.files),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
