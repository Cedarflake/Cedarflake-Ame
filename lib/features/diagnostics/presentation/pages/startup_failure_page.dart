import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_transient_feedback.dart";
import "../../application/diagnostics_controller.dart";
import "../widgets/diagnostic_feedback.dart";

class StartupFailurePage extends ConsumerWidget {
  const StartupFailurePage({
    required this.message,
    required this.copyDiagnostics,
    super.key,
  });

  final String message;
  final Future<void> Function() copyDiagnostics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diagnostics = ref.read(diagnosticsControllerProvider);
    final exportState = ref.watch(diagnosticExportStateProvider);
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.error_rounded, size: 48),
                    const SizedBox(height: 20),
                    Text(
                      context.l10n.startupFailureTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(message, textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: exportState.busy
                              ? null
                              : () => diagnostics.export(
                                  diagnosticSaveLabels(context.l10n),
                                ),
                          icon: const Icon(Symbols.file_download_rounded),
                          label: Text(context.l10n.diagnosticsExportAction),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _copyDiagnostics(context),
                          icon: const Icon(Symbols.content_copy_rounded),
                          label: Text(context.l10n.copyDiagnostics),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child:
                  buildDiagnosticFeedback(context, ref) ??
                  const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyDiagnostics(BuildContext context) async {
    try {
      await copyDiagnostics();
    } on Object {
      if (!context.mounted) return;
      showAmeTransientFeedback(
        context,
        message: context.l10n.photoTextCopyFailed,
        severity: AmeNotificationSeverity.error,
      );
      return;
    }
    if (!context.mounted) {
      return;
    }
    showAmeTransientFeedback(
      context,
      message: context.l10n.diagnosticsCopied,
      severity: AmeNotificationSeverity.success,
    );
  }
}
