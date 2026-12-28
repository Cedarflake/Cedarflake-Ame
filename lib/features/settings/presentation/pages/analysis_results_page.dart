import "package:flutter/services.dart";
import "package:material_symbols_icons/symbols.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_motion.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_scroll_motion.dart";
import "../../../../app/presentation/ame_typography.dart";
import "../widgets/analysis_settings_tool.dart";
import "../widgets/settings_section.dart";

/// Keep the settings scroll position and the surrounding workbench while viewing results.
class SettingsAnalysisPages extends StatefulWidget {
  const SettingsAnalysisPages({
    required this.tools,
    required this.builder,
    super.key,
  });

  final List<AnalysisSettingsTool> tools;
  final Widget Function(VoidCallback openResults) builder;

  @override
  State<SettingsAnalysisPages> createState() => _SettingsAnalysisPagesState();
}

class _SettingsAnalysisPagesState extends State<SettingsAnalysisPages> {
  bool _showResults = false;

  void _back() => setState(() => _showResults = false);

  @override
  Widget build(BuildContext context) {
    final active = _showResults && widget.tools.isNotEmpty;
    return AmeStateTransition(
      active: active,
      motion: AmeMotion.fadeThrough,
      child: widget.builder(() => setState(() => _showResults = true)),
      builder: (context, motion, settings) {
        final controls = ExcludeFocus(
          excluding: active,
          child: ExcludeSemantics(
            excluding: active,
            child: IgnorePointer(
              ignoring: active,
              child: FadeTransition(
                opacity: ReverseAnimation(motion),
                child: settings,
              ),
            ),
          ),
        );
        final results = ExcludeFocus(
          excluding: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: FadeTransition(
                opacity: motion,
                child: _AnalysisResultsPage(tools: widget.tools, onBack: _back),
              ),
            ),
          ),
        );
        return AnimatedBuilder(
          animation: motion,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              Visibility(
                visible: motion.value < 1,
                maintainState: true,
                child: controls,
              ),
              if (active || motion.value > 0) results,
            ],
          ),
        );
      },
    );
  }
}

class _AnalysisResultsPage extends StatelessWidget {
  const _AnalysisResultsPage({required this.tools, required this.onBack});
  final List<AnalysisSettingsTool> tools;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onBack},
      child: FocusScope(
        autofocus: true,
        child: AmeScrollMotion(
          child: SingleChildScrollView(
            key: const Key("analysis-results"),
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 64),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AmeTooltip.iconButton(
                          message: strings.back,
                          child: IconButton(
                            key: const Key("analysis-results-back"),
                            onPressed: onBack,
                            icon: const Icon(Symbols.arrow_back_rounded),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.analysisResults,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontWeight: ameFontWeightRegular),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SettingsSection(
                      children: [
                        for (final tool in tools)
                          AnalysisResultRow(
                            key: Key("result-${tool.id}"),
                            tool: tool,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
