import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "ame_localizations.dart";
import "ports/ame_system_accent.dart";

const ameFallbackSeedColor = Color(0xFF0B57D0);

typedef AmeSystemThemeWidgetBuilder =
    Widget Function(BuildContext context, Color seedColor, Locale locale);

class AmeSystemThemeBuilder extends ConsumerStatefulWidget {
  const AmeSystemThemeBuilder({
    this.preferredLocale,
    required this.builder,
    super.key,
  });

  final Locale? preferredLocale;
  final AmeSystemThemeWidgetBuilder builder;

  @override
  ConsumerState<AmeSystemThemeBuilder> createState() =>
      _AmeSystemThemeBuilderState();
}

class _AmeSystemThemeBuilderState extends ConsumerState<AmeSystemThemeBuilder>
    with WidgetsBindingObserver {
  late Locale _systemLocale;
  late final StreamSubscription<Color?> _changes;
  Color _seedColor = ameFallbackSeedColor;
  int _accentRevision = 0;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _systemLocale = resolveAmeLocales(
      binding.platformDispatcher.locales,
      ameSupportedLocales,
    );
    binding.addObserver(this);
    final accent = ref.read(ameSystemAccentProvider);
    _changes = accent.changes.listen(_accentChanged);
    unawaited(_loadSeedColor(accent));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _seedColor,
    widget.preferredLocale ?? _systemLocale,
  );

  @override
  void didChangeLocales(List<Locale>? locales) {
    final locale = resolveAmeLocales(locales, ameSupportedLocales);
    if (locale != _systemLocale) setState(() => _systemLocale = locale);
  }

  Future<void> _loadSeedColor(AmeSystemAccent accent) async {
    final requestedRevision = _accentRevision;
    final seedColor = await accent.read() ?? ameFallbackSeedColor;
    if (!mounted ||
        requestedRevision != _accentRevision ||
        seedColor == _seedColor) {
      return;
    }
    setState(() => _seedColor = seedColor);
  }

  void _accentChanged(Color? color) {
    _accentRevision += 1;
    if (!mounted || color == null || color == _seedColor) return;
    setState(() => _seedColor = color);
  }
}
