import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_choice.dart";
import "../../../../app/presentation/ame_dialog.dart";
import "../../../../app/presentation/ame_disclosure.dart";
import "../../../../app/presentation/ame_localizations.dart";
import "../../domain/library_file_operations.dart";
import "../library_file_strings.dart";
import "library_file_pattern_menu.dart";

class LibraryFileOrganizationFields extends StatelessWidget {
  const LibraryFileOrganizationFields({
    required this.rule,
    required this.onChanged,
    super.key,
  });
  final LibraryFileOrganizationRule rule;
  final ValueChanged<LibraryFileOrganizationRule> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 4),
      LibraryFileField(
        label: context.l10n.folderStructure,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AmeChoice<LibraryFileOrganizationRule>.menu(
            value: rule,
            maximumHeight: filePatternMenuHeight(context),
            entries: [
              for (final rule in LibraryFileOrganizationRule.values)
                AmeChoiceEntry(
                  value: rule,
                  label: LibraryFileStrings.rule(context.l10n, rule),
                ),
            ],
            onSelected: (value) {
              if (value != null && value != rule) {
                onChanged(value);
              }
            },
          ),
        ),
      ),
      AmeDisclosure(
        child:
            rule == LibraryFileOrganizationRule.direct ||
                rule == LibraryFileOrganizationRule.template
            ? null
            : SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    LibraryFileStrings.ruleDescription(context.l10n, rule),
                  ),
                ),
              ),
      ),
    ],
  );
}

class LibraryFileField extends StatelessWidget {
  const LibraryFileField({required this.label, required this.child, super.key});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (scale > 1.3 || MediaQuery.sizeOf(context).width < 540) {
      return AmeDialogField(label: label, child: child);
    }
    return Row(
      children: [
        SizedBox(
          width: 132 * scale,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(child: child),
      ],
    );
  }
}
