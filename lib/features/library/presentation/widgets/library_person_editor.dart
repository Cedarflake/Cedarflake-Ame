import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../application/library_people.dart";
import "../../domain/library_people.dart";
import "library_album_cover.dart";

class LibraryPersonEditor extends StatefulWidget {
  const LibraryPersonEditor(this.people, this.person, {super.key});
  final LibraryPeople people;
  final LibraryPerson person;

  @override
  State<LibraryPersonEditor> createState() => _LibraryPersonEditorState();
}

class _LibraryPersonEditorState extends State<LibraryPersonEditor> {
  late final _name = TextEditingController(text: widget.person.name);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final result = await widget.people.rename(widget.person, _name.text);
      if (mounted) Navigator.pop(context, result);
    } on Object {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return PopScope(
      canPop: !_saving,
      child: AmeDialog(
        title: strings.personEdit,
        content: AmeDialogBody(
          error: _failed ? strings.personNameFailure : null,
          children: [
            Row(
              spacing: 16,
              children: [
                SizedBox.square(
                  dimension: 44,
                  child: LibraryAlbumCover.person(widget.person),
                ),
                Expanded(
                  child: TextField(
                    key: const Key("person-name"),
                    autofocus: true,
                    enabled: !_saving,
                    controller: _name,
                    maxLength: 128,
                    decoration: InputDecoration(
                      labelText: strings.personName,
                      helperText: strings.personNameHelp,
                      helperMaxLines: 2,
                      counterText: "",
                    ),
                    onSubmitted: (_) => _save(),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key("person-save"),
            onPressed: _saving ? null : _save,
            child: Text(strings.save),
          ),
        ],
      ),
    );
  }
}
