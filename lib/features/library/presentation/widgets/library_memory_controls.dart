import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../../../app/window/ame_window_fullscreen.dart";
import "../../application/library_catalog.dart";
import "../../application/library_controller.dart";
import "../coordination/library_slideshow.dart";
import "../coordination/library_viewer_session.dart";

Future<LibraryPlaybackOptions?> chooseMemoryPlayback(
  BuildContext context, {
  LibraryPlaybackOptions initial = (seconds: 5, shuffle: false),
}) => showDialog<LibraryPlaybackOptions>(
  context: context,
  builder: (_) => _PlaybackOptions(initial: initial),
);

class LibraryMemoryControls extends ConsumerStatefulWidget {
  const LibraryMemoryControls({
    required this.session,
    required this.count,
    required this.onHide,
    super.key,
  });

  final LibraryViewerSession session;
  final int count;
  final Future<void> Function() onHide;

  @override
  ConsumerState<LibraryMemoryControls> createState() =>
      _LibraryMemoryControlsState();
}

class _LibraryMemoryControlsState extends ConsumerState<LibraryMemoryControls> {
  LibraryPlaybackOptions _options = (seconds: 5, shuffle: false);
  LibrarySlideshow? _order;
  Timer? _advance;
  bool _hiding = false;
  AmeWindowFullscreen? _fullscreen;
  bool _enteredFullscreen = false;

  @override
  void initState() {
    super.initState();
    final selection = widget.session.selection;
    final options = selection?.slideshow;
    if (options == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(selection, widget.session.selection)) {
        unawaited(_play(options));
      }
    });
  }

  @override
  void dispose() {
    _advance?.cancel();
    _order = null;
    _fullscreen?.removeListener(_onFullscreenChanged);
    super.dispose();
  }

  void _onFullscreenChanged() {
    if (_enteredFullscreen && _fullscreen?.isFullscreen != true) {
      _enteredFullscreen = false;
      _stop();
    }
  }

  void _stop() {
    _advance?.cancel();
    if (_order == null) return;
    setState(() => _order = null);
  }

  Future<void> _start() async {
    final selection = widget.session.selection;
    final options = await chooseMemoryPlayback(context, initial: _options);
    if (options == null ||
        !mounted ||
        !identical(selection, widget.session.selection)) {
      return;
    }
    await _play(options);
  }

  Future<void> _play(LibraryPlaybackOptions options) async {
    if (widget.count < 2) return;
    final session = widget.session;
    _options = options;
    final start = session.ordinal;
    if (start == null) return;
    final order = LibrarySlideshow(
      count: widget.count,
      start: start,
      shuffle: options.shuffle,
    );
    setState(() => _order = order);
    _fullscreen?.removeListener(_onFullscreenChanged);
    final fullscreen = ref.read(ameWindowFullscreenProvider);
    _fullscreen = fullscreen;
    if (fullscreen != null) {
      try {
        await fullscreen.setEnabled(true);
        if (!mounted || _order != order) return;
        _enteredFullscreen = fullscreen.isFullscreen;
        fullscreen.addListener(_onFullscreenChanged);
      } on Object {
        if (!mounted || _order != order) return;
        showAmeTransientFeedback(
          context,
          message: context.l10n.toggleFullscreenFailed,
          severity: AmeNotificationSeverity.error,
        );
      }
    }
    _schedule(order);
  }

  void _schedule(LibrarySlideshow order) {
    _advance?.cancel();
    _advance = Timer(
      Duration(seconds: _options.seconds),
      () => unawaited(_next(order)),
    );
  }

  Future<void> _next(LibrarySlideshow order) async {
    if (!mounted || _order != order) return;
    final session = widget.session;
    final selection = session.selection;
    if (selection == null ||
        widget.count != order.count ||
        session.sourceNotice != null) {
      _stop();
      return;
    }
    if (session.isNavigating ||
        ModalRoute.of(context)?.isCurrent == false ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden) {
      _schedule(order);
      return;
    }
    final index = order.next();
    if (index == null) {
      _stop();
      return;
    }
    final state = ref.read(libraryControllerProvider);
    try {
      final next = await loadSlideshowPhoto(
        ref.read(libraryCatalogProvider),
        state,
        index,
      );
      if (!mounted || _order != order) return;
      final current = ref.read(libraryControllerProvider);
      if (!identical(selection, session.selection) ||
          current.queryId != state.queryId ||
          session.isNavigating) {
        _stop();
        return;
      }
      if (next == null || current.catalogRevision != state.catalogRevision) {
        _stop();
        return;
      }
      session.open(next, ordinal: index);
      _schedule(order);
    } on Object {
      if (!mounted || _order != order) return;
      _stop();
      showAmeTransientFeedback(
        context,
        message: context.l10n.photoListFailed,
        severity: AmeNotificationSeverity.error,
      );
    }
  }

  Future<void> _hide() async {
    _stop();
    setState(() => _hiding = true);
    try {
      await widget.onHide();
    } finally {
      if (mounted) setState(() => _hiding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final playing = _order != null;
    final playLabel = playing ? strings.slideshowStop : strings.slideshow;
    final toggle = playing ? _stop : _start;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.count > 1)
          AmeTooltip(
            message: playLabel,
            child: IconButton(
              key: const Key("memory-playback"),
              onPressed: _hiding ? null : toggle,
              icon: Icon(
                playing ? Symbols.stop_rounded : Symbols.slideshow_rounded,
                semanticLabel: playLabel,
              ),
            ),
          ),
        AmeTooltip(
          message: strings.memoryHidePhoto,
          child: IconButton(
            key: const Key("memory-hide"),
            onPressed: _hiding ? null : _hide,
            icon: Icon(
              Symbols.visibility_off_rounded,
              semanticLabel: strings.memoryHidePhoto,
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaybackOptions extends StatefulWidget {
  const _PlaybackOptions({required this.initial});
  final LibraryPlaybackOptions initial;
  @override
  State<_PlaybackOptions> createState() => _PlaybackOptionsState();
}

class _PlaybackOptionsState extends State<_PlaybackOptions> {
  late int _seconds = widget.initial.seconds;
  late bool _shuffle = widget.initial.shuffle;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AmeDialog(
      title: strings.slideshow,
      contentWidth: 336,
      content: AmeDialogBody(
        children: [
          AmeDialogField(
            label: strings.slideshowInterval,
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                selected: {_seconds},
                segments: [
                  for (final seconds in [3, 5, 10])
                    ButtonSegment(
                      value: seconds,
                      label: Text(strings.slideshowSeconds(seconds)),
                    ),
                ],
                onSelectionChanged: (values) =>
                    setState(() => _seconds = values.single),
              ),
            ),
          ),
          SwitchListTile(
            shape: AmeChoiceTileStyle.shape,
            overlayColor: AmeChoiceTileStyle.controlOverlay,
            contentPadding: EdgeInsets.zero,
            title: Text(
              strings.slideshowShuffle,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            value: _shuffle,
            onChanged: (value) => setState(() => _shuffle = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton.icon(
          key: const Key("memory-play"),
          icon: const Icon(Symbols.play_arrow_rounded),
          onPressed: () =>
              Navigator.pop(context, (seconds: _seconds, shuffle: _shuffle)),
          label: Text(strings.slideshowPlay),
        ),
      ],
    );
  }
}
