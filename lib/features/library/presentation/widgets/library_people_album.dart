import "dart:async";
import "dart:math" as math;

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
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

  late final _index = widget.people.index;
  late int _erased;
  int _cursor = 0;
  int _inspected = 0;
  int _offset = 0;
  final _previous = <int>[];
  int _epoch = 0;
  bool _ready = false;
  bool _reading = false;
  bool _failed = false;
  LibraryPeoplePage? _page;

  @override
  void initState() {
    super.initState();
    _erased = _index.erased;
    _index.addListener(_changed);
    unawaited(_inspect());
  }

  Future<void> _inspect() async {
    await _index.inspect();
    if (!mounted) return;
    _ready = true;
    await _read(_index.status.cursor, 0);
  }

  @override
  void dispose() {
    _index.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!_ready) return;
    final p = _index.status;
    if (_erased != _index.erased) {
      _epoch++;
      _erased = _index.erased;
      _cursor = 0;
      _inspected = 0;
      _offset = 0;
      _previous.clear();
      _reading = false;
      _failed = false;
      _page = null;
    }
    // Page against one cutoff while the user browses. Keep the first
    // usable results visible until the current pass reaches a boundary.
    if (!_reading &&
        !_failed &&
        _offset == 0 &&
        p.cursor != _cursor &&
        (!p.active ||
            p.cursor > 0 && _cursor == 0 ||
            _page?.people.isEmpty == true && p.completed - _inspected >= 24)) {
      unawaited(_read(p.cursor, 0));
    } else {
      setState(() {});
    }
  }

  Future<void> _read(int cursor, int offset) async {
    final request = ++_epoch;
    _inspected = _index.status.completed;
    setState(() {
      _reading = true;
      _failed = false;
    });
    try {
      final page = await widget.people.page(cursor: cursor, offset: offset);
      if (!mounted || request != _epoch) return;
      if (offset == 0) {
        _previous.clear();
      } else if (offset > _offset) {
        _previous.add(_offset);
      } else if (offset < _offset) {
        _previous.removeLast();
      }
      final first = _page?.people.isNotEmpty != true;
      _cursor = cursor;
      _offset = offset;
      _page = page;
      if (first && _selected == null && page.people.isNotEmpty) {
        _open(page.people.first);
      }
    } on Object {
      if (!mounted || request != _epoch) return;
      _failed = true;
    }
    _reading = false;
    _changed();
  }

  Future<void> _edit(LibraryPerson person) async {
    final erased = _erased;
    final updated = await showDialog<LibraryPerson>(
      context: context,
      builder: (_) => LibraryPersonEditor(widget.people, person),
    );
    if (!mounted || erased != _erased || updated == null) return;
    ref.read(libraryPersonHeadingProvider.notifier).renamed(updated);
    await _read(_cursor, _offset);
  }

  void _open(LibraryPerson person) {
    if (widget.selecting) return;
    ref.read(libraryPersonHeadingProvider.notifier).show(person);
    widget.onSelect(
      LibraryPersonCollection(personId: person.id, cursor: _cursor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final status = _index.status;
    final page = _page;
    final presentation = LibraryIndexPresentation(
      index: _index,
      ready: _ready,
      hasRetainedData: page?.hasRecords == true,
      labels: (
        id: "people",
        intro: _index.bundled ? strings.peopleLocalIntro : strings.peopleIntro,
        prepare: strings.peoplePreparing,
        start: strings.peopleStart,
        stopping: strings.peopleStopping,
        progress: strings.qualityProgress,
      ),
    );
    final error = status.stage == LibraryIndexStage.failed
        ? strings.peopleFailure
        : _failed
        ? strings.peopleListFailure
        : null;
    final actions = [
      ...presentation.actions(context),
      if (_failed)
        TextButton.icon(
          onPressed: () =>
              _read(_cursor == 0 ? status.cursor : _cursor, _offset),
          icon: const Icon(Symbols.refresh_rounded),
          label: Text(strings.retry),
        ),
    ];
    final hasRows = page != null && (page.people.isNotEmpty || _offset > 0);
    if (!hasRows && _selected == null) {
      return LibrarySidebarContent(
        alignment: Alignment.topCenter,
        child: LibraryGalleryMessage(
          icon: Symbols.people_rounded,
          title:
              error ??
              (_ready &&
                      !_reading &&
                      !status.active &&
                      (_index.enabled || page?.hasRecords == true)
                  ? strings.peopleMissing
                  : strings.peopleTitle),
          action: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              if (!_ready || _reading)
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
          if (_previous.isNotEmpty)
            IconButton(
              tooltip: strings.previousPage,
              onPressed: _reading || widget.selecting
                  ? null
                  : () => _read(_cursor, _previous.last),
              icon: const Icon(Symbols.chevron_left_rounded),
            ),
          Expanded(
            child: AmeScrollMotion(
              key: ValueKey(_offset),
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
                    onTap: widget.selecting || _reading
                        ? null
                        : () => _open(person),
                    onEdit: widget.selecting || _reading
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
              onPressed: _reading || widget.selecting
                  ? null
                  : () => _read(_cursor, next),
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
