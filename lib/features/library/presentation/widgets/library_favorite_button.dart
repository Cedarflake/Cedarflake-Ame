import "dart:async";

import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_symbols_icons/symbols.dart";

import "../../../../app/presentation/ame_localizations.dart";
import "../../../../app/presentation/ame_overlay_semantics.dart";
import "../../../../app/presentation/ame_transition_icon.dart";
import "../../application/library_organization_actions.dart";
import "../../domain/library_organization.dart";

class LibraryFavoriteButton extends ConsumerWidget {
  const LibraryFavoriteButton({
    required this.target,
    this.enabled = true,
    super.key,
  });
  final LibraryOrganizationTarget target;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(libraryOrganizationInspectionProvider(target));
    final saving = ref.watch(
      libraryOrganizationActionsProvider.select((value) => value.saving),
    );
    final favorite = status.value?.decisions.singleOrNull?.favorite;
    final label = _label(
      context.l10n,
      favorite: favorite,
      saving: saving,
      error: status.error,
    );
    VoidCallback? action;
    if (enabled && !saving && !status.hasError) {
      if (favorite != null) {
        action = () => unawaited(
          ref
              .read(libraryOrganizationActionsProvider.notifier)
              .favorite(target, !favorite),
        );
      }
    }
    return AmeTooltip(
      message: label,
      child: IconButton(
        key: const Key("viewer-favorite"),
        iconSize: 20,
        isSelected: favorite ?? false,
        onPressed: action,
        icon: AmeSelectionIcon(
          key: ValueKey(favorite == null ? null : target),
          icon: Symbols.favorite_rounded,
          selected: favorite ?? false,
          size: 20,
          semanticLabel: label,
        ),
      ),
    );
  }

  String _label(
    AppLocalizations strings, {
    required bool? favorite,
    required bool saving,
    required Object? error,
  }) {
    if (error is LibraryOrganizationFailure &&
        error.code == "organization_evidence_pending") {
      return strings.checkingPhotoContent;
    }
    if (error != null) {
      return strings.favoritesUnavailable;
    }
    if (saving) {
      return strings.savingChanges;
    }
    if (favorite == null) {
      return strings.loadingFavoriteStatus;
    }
    return favorite ? strings.removeFavorite : strings.addFavorite;
  }
}
