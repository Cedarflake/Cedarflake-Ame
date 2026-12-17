import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/messages/ame_message.dart";
import "../../../../app/notifications/ame_notification_controller.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_rule_albums.dart";
import "../../domain/library_gallery_group.dart";
import "../../domain/library_models.dart";
import "../../domain/library_rule_albums.dart";
import "../coordination/library_metadata_filter_summary.dart";

enum LibraryRuleEdit { create, update, rename, remove }

Future<LibraryRuleAlbum?> showLibraryRuleEditor(
  BuildContext context, {
  required LibraryRuleEdit action,
  LibraryRuleCriteria? criteria,
  LibraryRuleAlbum? previous,
  String? scopeLabel,
}) => showDialog<LibraryRuleAlbum>(
  context: context,
  builder: (_) => _Editor(
    action: action,
    criteria: criteria,
    previous: previous,
    scopeLabel: scopeLabel,
  ),
);

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    required this.action,
    this.criteria,
    this.previous,
    this.scopeLabel,
  });
  final LibraryRuleEdit action;
  final LibraryRuleCriteria? criteria;
  final LibraryRuleAlbum? previous;
  final String? scopeLabel;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final _name = TextEditingController(text: widget.previous?.name);
  String? _failure;
  bool _saving = false;
  bool get _deleting => widget.action == LibraryRuleEdit.remove;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = ref.read(libraryRuleStoreProvider);
    if (store == null) return;
    final name = _name.text.trim();
    if (!_deleting &&
        (name.isEmpty ||
            name.runes.length > 128 ||
            name.runes.any((r) => r < 32))) {
      setState(() => _failure = "organization_album_name_invalid");
      return;
    }
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      final previous = widget.previous;
      late final LibraryRuleAlbum result;
      if (_deleting) {
        result = previous!;
        await store.remove(result);
      } else {
        final criteria = widget.criteria ?? await store.resolve(previous!);
        if (!mounted) return;
        result = await store.save(
          name: name,
          criteria: criteria,
          previous: previous,
        );
      }
      if (!mounted) return;
      ref.invalidate(libraryRulePageProvider);
      if (widget.action == LibraryRuleEdit.create) {
        ref
            .read(ameNotificationControllerProvider.notifier)
            .publish(
              const AmeNotificationDraft(
                title: AmeLabel.ruleSaved,
                message: AmeRawMessage(""),
                severity: AmeNotificationSeverity.success,
              ),
            );
      }
      Navigator.of(context).pop(result);
    } on Object catch (error) {
      if (!mounted) return;
      final code = error is LibraryRuleFailure ? error.code : "unknown";
      if (code == "rule_album_changed") ref.invalidate(libraryRulePageProvider);
      setState(() {
        _saving = false;
        _failure = code;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final title = switch (widget.action) {
      LibraryRuleEdit.create => strings.ruleSave,
      LibraryRuleEdit.update => strings.ruleUpdate,
      LibraryRuleEdit.rename => strings.renameAlbum,
      LibraryRuleEdit.remove => strings.ruleDelete,
    };
    final nameError = switch (_failure) {
      "organization_album_name_invalid" => strings.albumNameInvalid,
      "rule_album_name_taken" => strings.albumNameTaken,
      _ => null,
    };
    return PopScope(
      canPop: !_saving,
      child: AmeDialog(
        title: title,
        content: AmeDialogBody(
          error: nameError != null || _failure == null
              ? null
              : _failure == "rule_album_changed"
              ? strings.ruleChanged
              : _deleting
              ? strings.ruleDeleteFailed
              : strings.ruleSaveFailed,
          children: [
            if (_deleting)
              Text(strings.ruleDeleteDetails(widget.previous!.name))
            else ...[
              TextField(
                key: const Key("library-rule-name"),
                controller: _name,
                autofocus: true,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: strings.albumName,
                  errorText: nameError,
                ),
                onSubmitted: (_) => _save(),
              ),
              if (widget.criteria case final criteria?) ...[
                Text(
                  _summary(strings, criteria),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Text(strings.ruleHint),
              ],
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key("library-rule-confirm"),
            onPressed: _saving ? null : _save,
            child: Text(_deleting ? strings.deleteAction : strings.save),
          ),
        ],
      ),
    );
  }

  String _summary(AppLocalizations strings, LibraryRuleCriteria criteria) {
    final query = criteria.query;
    return [
      ?widget.scopeLabel,
      if (criteria.description case final description?)
        "${strings.searchContent} · $description",
      if (query.searchText.isNotEmpty)
        "${strings.searchNamePath} · ${query.searchText}",
      if (query.folderRelativePath != null)
        query.includeDescendants
            ? strings.showSubfolders
            : strings.hideSubfolders,
      if (query.groupFilter == LibraryGalleryGroupFilter.exact)
        strings.duplicatesOnly,
      if (query.groupFilter == LibraryGalleryGroupFilter.similar)
        strings.similarOnly,
      if (query.metadataFilter.isActive)
        LibraryMetadataFilterSummary(query.metadataFilter).description(strings),
    ].join("  ·  ");
  }
}
