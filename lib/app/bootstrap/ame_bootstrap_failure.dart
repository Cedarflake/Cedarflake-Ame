import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../features/library/application/ports/library_catalog.dart";
import "../../features/settings/domain/ame_preferences.dart";
import "../../features/settings/presentation/ame_language_preference.dart";
import "../../features/settings/presentation/ame_theme_preference.dart";
import "../presentation/ame_localizations.dart";
import "../presentation/ame_system_theme.dart";
import "../presentation/ame_theme.dart";
import "../window/ame_build_identity.dart";
import "../window/ame_window_frame.dart";
import "../../features/diagnostics/presentation/pages/startup_failure_page.dart";
import "../../features/library/application/library_platform_actions.dart";
import "diagnostic_error_projection.dart";

class AmeBootstrapFailure extends ConsumerWidget {
  const AmeBootstrapFailure({
    required this.error,
    required this.preferences,
    super.key,
  });

  final Object error;
  final AmePreferences preferences;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = diagnosticErrorEvent(error);
    return AmeSystemThemeBuilder(
      preferredLocale: amePreferredLocale(preferences.language),
      builder: (context, seedColor, locale) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        localeListResolutionCallback: resolveAmeLocales,
        supportedLocales: ameSupportedLocales,
        localizationsDelegates: ameLocalizationsDelegates,
        theme: buildAmeTheme(seedColor: seedColor, locale: locale),
        darkTheme: buildAmeTheme(
          brightness: Brightness.dark,
          seedColor: seedColor,
          locale: locale,
        ),
        themeMode: ameThemeMode(preferences.theme),
        home: Builder(
          builder: (context) => AmeWindowFrame(
            child: StartupFailurePage(
              message: bootstrapFailureMessage(context.l10n, error),
              copyDiagnostics: () => ref
                  .read(libraryPlatformActionsProvider)
                  .copyText(
                    [
                      const AmeBuildIdentity.current().applicationLabel,
                      event.code,
                      event.nativeCode?.label,
                    ].whereType<String>().join("\n"),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

String bootstrapFailureMessage(AppLocalizations strings, Object error) {
  if (error case LibraryCatalogFailure(:final code)) {
    return switch (code) {
      "catalog_schema_unsupported" => strings.startupUnsupportedCatalog,
      "catalog_database_error" => strings.startupDatabaseError,
      _ => strings.startupCatalogError,
    };
  }
  return strings.startupComponentError;
}
