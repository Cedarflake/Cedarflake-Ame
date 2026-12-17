import "package:material_ui/material_ui.dart";
import "package:material_symbols_icons/symbols.dart";

import "ame_action_theme.dart";
import "ame_disclosure.dart";
import "ame_localizations.dart";
import "ame_progress.dart";

class AmeDialog extends StatelessWidget {
  const AmeDialog({
    required this.title,
    required this.content,
    required this.actions,
    this.loadingLabel,
    this.isLoading = false,
    this.scrollable = true,
    this.contentWidth = 440,
    super.key,
  });

  final String title;
  final Widget content;
  final List<Widget> actions;
  final String? loadingLabel;
  final bool isLoading;
  final bool scrollable;
  final double contentWidth;

  @override
  Widget build(BuildContext context) => AmeActionTheme(
    child: AlertDialog(
      title: Text(title),
      scrollable: scrollable,
      content: SizedBox(
        width: contentWidth,
        child: loadingLabel == null
            ? content
            : AmeDialogContent(
                isLoading: isLoading,
                loadingLabel: loadingLabel!,
                child: content,
              ),
      ),
      actions: actions,
    ),
  );
}

class AmeDialogContent extends StatelessWidget {
  const AmeDialogContent({
    required this.isLoading,
    required this.loadingLabel,
    required this.child,
    super.key,
  });

  final bool isLoading;
  final String loadingLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        Visibility(
          visible: !isLoading,
          maintainSize: true,
          maintainState: true,
          maintainAnimation: true,
          child: child,
        ),
        Positioned.fill(
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: AmeLoadingProgress(
                active: isLoading,
                semanticsLabel: loadingLabel,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class AmeDialogBody extends StatelessWidget {
  const AmeDialogBody({required this.children, this.error, super.key});

  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, child) in children.indexed) ...[
        if (index > 0) const SizedBox(height: 16),
        child,
      ],
      // Resize the changing row only. A nested icon picker owns its own size.
      AmeDialogError.transition(error),
    ],
  );
}

class AmeDialogError extends StatelessWidget {
  const AmeDialogError(this.message, {super.key});

  final String message;

  static Widget transition(String? message) => AmeDisclosure(
    child: message == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 16),
            child: AmeDialogError(message),
          ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Symbols.error_rounded, size: 24, color: theme.colorScheme.error),
        const SizedBox(width: 12),
        Expanded(
          child: SelectableText(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ),
      ],
    );
  }
}

class AmeDialogReadFailure extends StatelessWidget {
  const AmeDialogReadFailure({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: IntrinsicWidth(
          child: AmeDialogBody(
            children: [
              AmeDialogError(message),
              Align(
                alignment: Alignment.center,
                child: FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: const Icon(Symbols.refresh_rounded),
                  label: Text(context.l10n.retry),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class AmeDialogField extends StatelessWidget {
  const AmeDialogField({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      child,
    ],
  );
}

class AmeDialogItem extends StatelessWidget {
  const AmeDialogItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle case final text?) ...[
              const SizedBox(height: 4),
              Text(text, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
      if (trailing case final action?) ...[const SizedBox(width: 12), action],
    ],
  );
}
