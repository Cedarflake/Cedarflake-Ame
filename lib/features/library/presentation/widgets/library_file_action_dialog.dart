import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../application/directory_picker.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_dialog_location.dart";
import "../../application/library_file_operations.dart";
import "../../application/library_file_selection.dart";
import "../../domain/library_file_operations.dart";
import "../library_file_strings.dart";
import "library_path_text.dart";
import "library_file_template_field.dart";
import "library_file_organization_fields.dart";
import "library_metadata_editor.dart";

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
  final command = await showDialog<LibraryFileCommand>(
    context: context,
    builder: (_) => _FileActionDialog(
      session: session,
      action: action,
      initialName: initialName,
      initialRule: initialRule,
    ),
  );
  if (command == null) {
    await session.close();
    return null;
  } else {
    return LibraryFileActionSubmission(commands.execute(session, command));
  }
}

class _FileActionDialog extends ConsumerStatefulWidget {
  const _FileActionDialog({
    required this.session,
    required this.action,
    this.initialName,
    required this.initialRule,
  });
  final LibraryFileSelectionSession session;
  final LibraryFileAction action;
  final String? initialName;
  final LibraryFileOrganizationRule initialRule;
  @override
  ConsumerState<_FileActionDialog> createState() => _FileActionDialogState();
}

class _FileActionDialogState extends ConsumerState<_FileActionDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );
  LibraryFileSelectionSummary? _summary;
  LibraryFileFailure? _failure;
  String? _directory;
  late LibraryMetadataEdit? _metadataEdit =
      widget.action == LibraryFileAction.removePrivateMetadata
      ? const LibraryMetadataEdit.removePrivate()
      : null;
  String? _reviewedTemplate;
  int _templateGeneration = 0;
  bool _permanent = false;
  bool _updateOriginal = false;
  bool _picking = false;
  late LibraryFileOrganizationRule _rule = widget.initialRule;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      final summary = await widget.session.prepare();
      if (widget.action == LibraryFileAction.rename &&
          widget.initialName == null &&
          summary.files == 1) {
        final sample = await widget.session.namingExamples(
          "[name]",
          rename: true,
        );
        if (!mounted) return;
        final original = sample.first.original;
        final dot = original.lastIndexOf(".");
        _name.value = TextEditingValue(
          text: original,
          selection: TextSelection(
            baseOffset: 0,
            extentOffset: dot > 0 ? dot : original.length,
          ),
        );
      }
      if (mounted) setState(() => _summary = summary);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _failure = error is LibraryFileFailure
              ? error
              : LibraryFileFailure("file_operation_failed", error.toString()),
        );
      }
    }
  }

  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final path = await ref.read(directoryPickerProvider).pickDirectory();
      if (mounted && path != null) {
        setState(() {
          _directory = path;
          _failure = null;
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _failure = LibraryFileFailure(
            "file_operation_destination_unavailable",
            error.toString(),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Widget _destinationField(BuildContext context) => LibraryFileField(
    label: context.l10n.destinationFolder,
    child: _directory == null
        ? Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _picking ? null : _pick,
              icon: const Icon(Symbols.folder_open_rounded),
              label: Text(context.l10n.chooseFolder),
            ),
          )
        : AmeDialogPath(
            alignment: AlignmentDirectional.centerEnd,
            path: displayLibraryPath(_directory!),
            trailing: TextButton(
              onPressed: _picking ? null : _pick,
              child: Text(context.l10n.change),
            ),
          ),
  );

  Widget _metadataDestination(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _FileOption(
        checkboxKey: const Key("library-file-update-original"),
        label: context.l10n.metadataEditOriginal,
        value: _updateOriginal,
        onChanged: _picking
            ? null
            : (value) => setState(() {
                _updateOriginal = value;
                _failure = null;
              }),
      ),
      AmeDisclosure(
        child: _updateOriginal
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _destinationField(context),
              ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final metadata =
        widget.action == LibraryFileAction.editMetadata ||
        widget.action == LibraryFileAction.removePrivateMetadata;
    final destination =
        metadata ||
        widget.action == LibraryFileAction.copy ||
        widget.action == LibraryFileAction.move;
    final rename = widget.action == LibraryFileAction.rename;
    final deletion = widget.action == LibraryFileAction.recycle;
    final batchRename = rename && (_summary?.files ?? 0) > 1;
    final custom = batchRename || _rule == LibraryFileOrganizationRule.template;
    final canSubmit =
        !ref.watch(libraryFileActionsProvider).busy &&
        _summary != null &&
        _summary!.files > 0 &&
        _failure == null &&
        !_picking &&
        (!destination || _updateOriginal || _directory != null) &&
        (!metadata || _metadataEdit != null) &&
        (custom
            ? _reviewedTemplate != null
            : !rename || _name.text.trim().isNotEmpty);
    final label = LibraryFileStrings.action(context.l10n, widget.action);
    final title = metadata ? label : context.l10n.photoOperation(label);
    final confirm = switch (widget.action) {
      LibraryFileAction.editMetadata ||
      LibraryFileAction.removePrivateMetadata =>
        _updateOriginal
            ? context.l10n.metadataUpdateOriginal
            : context.l10n.metadataSaveCopy,
      LibraryFileAction.recycle when _permanent =>
        context.l10n.deletePermanently,
      _ => label,
    };
    final count = _summary?.files ?? 0;
    final preparationFailed = _summary == null && _failure != null;
    final generation = _templateGeneration;
    final window = MediaQuery.sizeOf(context);
    final wide =
        custom &&
        count > 0 &&
        window.width >= 900 &&
        MediaQuery.textScalerOf(context).scale(14) < 20;
    final options = switch (widget.action) {
      LibraryFileAction.editMetadata => LibraryMetadataEditor(
        destination: _metadataDestination(context),
        updateOriginal: _updateOriginal,
        selection: widget.session.selection,
        onChanged: (edit) => setState(() => _metadataEdit = edit),
      ),
      LibraryFileAction.removePrivateMetadata => LibraryMetadataPrivacy(
        destination: _metadataDestination(context),
        updateOriginal: _updateOriginal,
      ),
      LibraryFileAction.copy || LibraryFileAction.move => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _destinationField(context),
          LibraryFileOrganizationFields(
            rule: _rule,
            onChanged: (value) => setState(() {
              _rule = value;
              _reviewedTemplate = null;
              _templateGeneration++;
            }),
          ),
        ],
      ),
      _ => null,
    };
    final actions = <Widget>[
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(
          preparationFailed ? context.l10n.back : context.l10n.cancel,
        ),
      ),
      if (!preparationFailed)
        FilledButton(
          onPressed: canSubmit
              ? () => Navigator.pop(
                  context,
                  LibraryFileCommand(
                    _permanent
                        ? LibraryFileAction.deletePermanently
                        : widget.action,
                    directory: _updateOriginal ? null : _directory,
                    updateOriginal: _updateOriginal,
                    metadataEdit: _metadataEdit,
                    name: rename && !batchRename ? _name.text.trim() : null,
                    template: custom ? _reviewedTemplate : null,
                    rule: custom ? LibraryFileOrganizationRule.template : _rule,
                  ),
                )
              : null,
          child: Text(confirm),
        ),
    ];
    return AmeDialog(
      contentWidth: wide ? 944 : 440,
      isLoading: _summary == null && _failure == null,
      loadingLabel: context.l10n.readingPhotos,
      title: switch (widget.action) {
        LibraryFileAction.recycle when _summary != null =>
          LibraryFileStrings.deletionTitle(context.l10n, _summary!),
        _ when (destination || rename) && count > 1 =>
          "$title · ${context.l10n.fileCount(count)}",
        _ => title,
      },
      content: preparationFailed
          ? AmeDialogError(
              LibraryFileStrings.failure(
                context.l10n,
                _failure,
                action: widget.action,
                selection: widget.session.selection,
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (custom && _summary != null)
                  LibraryFileTemplateField(
                    key: ValueKey(_templateGeneration),
                    session: widget.session,
                    rename: batchRename,
                    count: count,
                    wide: wide,
                    destination: options,
                    onReviewed: (pattern) {
                      if (mounted && generation == _templateGeneration) {
                        setState(() => _reviewedTemplate = pattern);
                      }
                    },
                  )
                else
                  ?options,
                if (rename && !batchRename) ...[
                  TextField(
                    controller: _name,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: context.l10n.fileNameLabel,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                if (deletion) ...[
                  if (_summary == null || _summary!.files > 0) ...[
                    Text(
                      _permanent
                          ? context.l10n.permanentDeleteWarning
                          : context.l10n.recycleWarning,
                    ),
                    const SizedBox(height: 8),
                    _FileOption(
                      checkboxKey: const Key("library-file-permanent-delete"),
                      label: context.l10n.deletePermanently,
                      value: _permanent,
                      onChanged: (value) => setState(() => _permanent = value),
                    ),
                  ],
                ],
                AmeDialogError.transition(
                  _failure == null
                      ? null
                      : LibraryFileStrings.failure(
                          context.l10n,
                          _failure,
                          action: widget.action,
                        ),
                ),
              ],
            ),
      actions: custom && count > 0 && !preparationFailed
          ? [_PreviewActions(wide: wide, actions: actions)]
          : actions,
    );
  }
}

class _FileOption extends StatelessWidget {
  const _FileOption({
    required this.checkboxKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key checkboxKey;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: change == null ? null : () => change(!value),
        child: Row(
          children: [
            Checkbox(
              key: checkboxKey,
              value: value,
              onChanged: change == null
                  ? null
                  : (next) => change(next ?? false),
            ),
            const SizedBox(width: 4),
            Flexible(child: Text(label)),
          ],
        ),
      ),
    );
  }
}

class _PreviewActions extends StatelessWidget {
  const _PreviewActions({required this.wide, required this.actions});
  final bool wide;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = Text(
      context.l10n.fileTemplateConflict,
      key: const Key("file-preview-conflict"),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    if (!wide) {
      return SizedBox(
        width: 440,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            hint,
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: actions),
          ],
        ),
      );
    }
    return SizedBox(
      width: 944,
      child: FileTemplateColumns(
        preview: Row(
          spacing: 8,
          children: [
            Expanded(child: hint),
            ...actions,
          ],
        ),
      ),
    );
  }
}
