import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../application/library_file_operations.dart";
import "../../domain/library_file_operations.dart";
import "../../domain/library_organization.dart";
import "../coordination/library_file_action.dart";

class LibraryDeleteFileAction extends ConsumerWidget {
  const LibraryDeleteFileAction({
    required this.target,
    required this.builder,
    this.enabled = true,
    super.key,
  });

  final LibraryOrganizationTarget target;
  final Widget Function(BuildContext, VoidCallback?) builder;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(libraryFileActionsProvider).busy;
    return builder(
      context,
      !enabled || busy
          ? null
          : () => showLibraryFileAction(
              context: context,
              ref: ref,
              selection: LibraryFilesAtLocations([target]),
              action: LibraryFileAction.recycle,
            ),
    );
  }
}
