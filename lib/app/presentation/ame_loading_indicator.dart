import "package:material_ui/material_ui.dart";

import "ame_localizations.dart";
import "ame_motion.dart";

class AmeLoadingIndicator extends StatelessWidget {
  const AmeLoadingIndicator({this.size = 48, this.semanticsLabel, super.key});

  final double size;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: !AmeMotion.reducedOf(context),
    child: RepaintBoundary(
      child: LoadingIndicator(
        constraints: BoxConstraints.tightFor(width: size, height: size),
        semanticsLabel: semanticsLabel ?? context.l10n.loading,
      ),
    ),
  );
}
