import "dart:math" as math;

import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";

class LibraryLoadingIndicator extends StatelessWidget {
  const LibraryLoadingIndicator({
    this.maximumDimension = 36,
    this.minimumInset = 12,
    super.key,
  });

  final double maximumDimension;
  final double minimumInset;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : maximumDimension + minimumInset;
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : maximumDimension + minimumInset;
        final dimension = math.min(
          maximumDimension,
          math.max(
            0.0,
            math.min(availableWidth, availableHeight) - minimumInset,
          ),
        );
        if (dimension < 8) {
          return const SizedBox.shrink();
        }
        return Center(
          child: AmeLoadingProgress(
            size: dimension,
            semanticsLabel: context.l10n.loadingPhotosShort,
          ),
        );
      },
    );
  }
}
