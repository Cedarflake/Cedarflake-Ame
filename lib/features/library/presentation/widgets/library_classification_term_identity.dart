import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../domain/library_organization.dart";
import "library_album_icon.dart";

class LibraryClassificationTermIdentity extends StatefulWidget {
  const LibraryClassificationTermIdentity({
    required this.name,
    required this.icon,
    required this.enabled,
    required this.onIconChanged,
    required this.onNameChanged,
    required this.validator,
    super.key,
  });

  final TextEditingController name;
  final LibraryAlbumIcon icon;
  final bool enabled;
  final ValueChanged<LibraryAlbumIcon> onIconChanged;
  final ValueChanged<String> onNameChanged;
  final FormFieldValidator<String> validator;

  @override
  State<LibraryClassificationTermIdentity> createState() =>
      _LibraryClassificationTermIdentityState();
}

class _LibraryClassificationTermIdentityState
    extends State<LibraryClassificationTermIdentity> {
  bool _choosingIcon = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        key: const Key("classification-term-name"),
        controller: widget.name,
        autofocus: true,
        enabled: widget.enabled,
        decoration: InputDecoration(
          labelText: context.l10n.smartAlbumTermName,
          filled: true,
          icon: SizedBox.square(
            dimension: 48,
            child: AmeTooltip(
              message: context.l10n.chooseAlbumIcon,
              child: IconButton.filledTonal(
                key: const Key("classification-term-choose-icon"),
                isSelected: _choosingIcon,
                icon: Icon(libraryAlbumIcon(widget.icon)),
                onPressed: widget.enabled
                    ? () => setState(() => _choosingIcon = !_choosingIcon)
                    : null,
              ),
            ),
          ),
        ),
        validator: widget.validator,
        onChanged: widget.onNameChanged,
      ),
      AmeDisclosure(
        child: _choosingIcon
            ? Padding(
                padding: const EdgeInsets.only(top: 16),
                child: LibraryAlbumIconPicker(
                  value: widget.icon,
                  onChanged: widget.enabled
                      ? (icon) {
                          widget.onIconChanged(icon);
                          setState(() => _choosingIcon = false);
                        }
                      : null,
                ),
              )
            : null,
      ),
    ],
  );
}
