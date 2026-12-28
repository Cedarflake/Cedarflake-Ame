import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_progress.dart";
import "library_workbench_metrics.dart";

class LibrarySidebarLoadingTile extends StatelessWidget {
  const LibrarySidebarLoadingTile({
    required this.semanticsLabel,
    this.height = LibraryWorkbenchMetrics.sidebarRowHeight,
    super.key,
  });

  final String semanticsLabel;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: SizedBox.square(
        dimension: 18,
        child: AmeCircularProgress(
          strokeWidth: 2.5,
          semanticsLabel: semanticsLabel,
        ),
      ),
    ),
  );
}
