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
import "library_person_cover.dart";
import "library_person_editor.dart";
import "library_photo_index_controls.dart";
import "library_workbench_metrics.dart";

Future<LibraryPersonCollection?> showLibraryPeople(
  BuildContext context,
  LibraryPeople people, {
  required bool browse,
}) => showDialog<LibraryPersonCollection>(
  context: context,
  builder: (_) => _PeopleDialog(people, browse),
);

class _PeopleDialog extends ConsumerStatefulWidget {
  const _PeopleDialog(this.people, this.browse);
  final LibraryPeople people;
  final bool browse;

  @override
  ConsumerState<_PeopleDialog> createState() => _PeopleDialogState();
}

class _PeopleDialogState extends ConsumerState<_PeopleDialog> {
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
      _cursor = cursor;
      _offset = offset;
      _page = page;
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
    ref.read(libraryPersonHeadingProvider.notifier).show(person);
    Navigator.pop(
      context,
      LibraryPersonCollection(personId: person.id, cursor: _cursor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final status = _index.status;
    final page = _page;
    final failed = status.stage == LibraryIndexStage.failed;
    return LibraryPhotoIndexControls(
      title: strings.peopleTitle,
      contentWidth: 480,
      index: _index,
      ready: _ready,
      hasRetainedData: page?.hasRecords == true,
      labels: (
        id: "people",
        intro: strings.peopleIntro,
        prepare: strings.peoplePreparing,
        start: strings.peopleStart,
        resume: strings.resume,
        stopping: strings.peopleStopping,
        clear: strings.peopleClear,
        confirm: strings.peopleConfirm,
        impact: strings.peopleClearBody,
        progress: strings.qualityProgress,
      ),
      error: failed
          ? strings.peopleFailure
          : _failed
          ? strings.peopleListFailure
          : null,
      actions: [
        TextButton(
          key: const Key("people-close"),
          onPressed: () => Navigator.pop(context),
          child: Text(strings.close),
        ),
      ],
      children: [
        if (_failed)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _read(status.cursor, 0),
              icon: const Icon(Symbols.refresh_rounded),
              label: Text(strings.retry),
            ),
          ),
        if (page != null && (page.people.isNotEmpty || _offset > 0))
          _list(page),
        if (_reading && page == null) const AmeLinearProgress(),
        if (_ready &&
            !failed &&
            !_reading &&
            !_failed &&
            !status.active &&
            page != null &&
            page.people.isEmpty &&
            (_index.enabled || page.hasRecords))
          Text(strings.peopleMissing),
      ],
    );
  }

  Widget _list(LibraryPeoplePage page) {
    final strings = context.l10n;
    final next = page.nextOffset;
    final rowHeight = math.max(
      72.0,
      MediaQuery.textScalerOf(context).scale(38) + 32,
    );
    final capacity = (MediaQuery.sizeOf(context).height * 0.46 / rowHeight)
        .floor()
        .clamp(1, 5);
    final visible = math.min(page.people.length, capacity);
    final scrollable = page.people.length > visible;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: visible * rowHeight,
            child: AmeScrollMotion(
              key: ValueKey(_offset),
              child: Scrollbar(
                thumbVisibility: scrollable,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(scrollbars: false),
                  child: ListView.builder(
                    key: const Key("person-list"),
                    primary: true,
                    padding: EdgeInsetsDirectional.only(
                      end: scrollable ? 12 : 0,
                    ),
                    itemExtent: rowHeight,
                    itemCount: page.people.length,
                    itemBuilder: (context, i) {
                      final person = page.people[i];
                      return ListTile(
                        key: ValueKey("person-${person.id}"),
                        shape: LibraryWorkbenchMetrics.sidebarRowShape,
                        minTileHeight: rowHeight,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        leading: LibraryPersonCover(person),
                        title: Text(
                          person.name.isEmpty
                              ? strings.personUnnamed
                              : person.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(strings.photoCount(person.files)),
                        trailing: AmeTooltip(
                          message: strings.personEdit,
                          child: IconButton(
                            key: ValueKey("person-edit-${person.id}"),
                            onPressed: _reading ? null : () => _edit(person),
                            icon: const Icon(Symbols.edit_rounded),
                          ),
                        ),
                        onTap: _reading
                            ? null
                            : widget.browse
                            ? () => _open(person)
                            : () => _edit(person),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (_previous.isNotEmpty || next != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AmeTooltip(
                  message: strings.previousPage,
                  child: IconButton(
                    onPressed: _reading || _previous.isEmpty
                        ? null
                        : () => _read(_cursor, _previous.last),
                    icon: const Icon(Symbols.chevron_left_rounded),
                  ),
                ),
                AmeTooltip(
                  message: strings.nextPage,
                  child: IconButton(
                    onPressed: _reading || next == null
                        ? null
                        : () => _read(_cursor, next),
                    icon: const Icon(Symbols.chevron_right_rounded),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
