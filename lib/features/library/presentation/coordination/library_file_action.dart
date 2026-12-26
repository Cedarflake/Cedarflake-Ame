import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../application/library_file_operations.dart";
import "../../application/library_file_selection.dart";
import "../../domain/library_file_operations.dart";
import "../widgets/library_file_action_dialog.dart";

class LibraryFileActionSubmission {
  const LibraryFileActionSubmission(this.completion);
  final Future<LibraryFileProgress?> completion;
}

Future<LibraryFileActionSubmission?> showLibraryFileAction({
  required BuildContext context,
  required WidgetRef ref,
  required LibraryFileSelection selection,
  required LibraryFileAction action,
  String? initialName,
  LibraryFileOrganizationRule initialRule = LibraryFileOrganizationRule.direct,
}) async {
  final commands = ref.read(libraryFileActionsProvider.notifier);
  if (ref.read(libraryFileActionsProvider).busy) return null;
  final session = LibraryFileSelectionSession(
    ref.read(libraryFileOperationsProvider),
    selection,
  );
  var submitted = false;
  try {
    final command = await showDialog<LibraryFileCommand>(
      context: context,
      builder: (_) => LibraryFileActionDialog(
        session: session,
        action: action,
        initialName: initialName,
        initialRule: initialRule,
      ),
    );
    if (command == null) return null;
    final completion = commands.execute(session, command);
    submitted = true;
    return LibraryFileActionSubmission(completion);
  } finally {
    if (!submitted) await session.close();
  }
}
