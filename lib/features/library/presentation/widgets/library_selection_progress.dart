import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_progress.dart";
import "../../../../app/presentation/ame_feedback_card.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../domain/library_organization_batch.dart";

class LibrarySelectionProgress extends StatelessWidget {
  const LibrarySelectionProgress({this.progress, super.key});

  final LibraryBatchProgress? progress;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final strings = context.l10n;
    final phase = progress?.phase == LibraryBatchPhase.saving
        ? strings.saving
        : strings.preparing;
    final label = progress != null && progress.total > 0
        ? strings.selectionProgress(phase, progress.completed, progress.total)
        : phase;
    return AmeProgressVisibility(
      key: const Key("library-selection-progress"),
      delay: const Duration(milliseconds: 500),
      child: AmeFeedbackCard(
        title: label,
        severity: AmeNotificationSeverity.info,
        actions: const [],
        progress: AmeLinearProgress(
          delay: Duration.zero,
          semanticsLabel: label,
        ),
      ),
    );
  }
}
