import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../errors/app_failure.dart';
import '../errors/failure_message.dart';
import '../theme/tokens.dart';

/// Icon, text and an optional action. Used for empty and error states.
class MessageView extends StatelessWidget {
  const MessageView({
    required this.icon,
    required this.message,
    this.title,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final String? title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: Sizes.icon, color: theme.colorScheme.primary),
              const SizedBox(height: Spacing.md),
              if (title case final title?) ...[
                Text(
                  title,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Spacing.sm),
              ],
              Text(
                message,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              if (actions.isNotEmpty) const SizedBox(height: Spacing.lg),
              for (final action in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.sm),
                  child: action,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Offline and error states, with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = asFailure(error);
    return MessageView(
      icon: failure is OfflineFailure
          ? Icons.cloud_off_outlined
          : Icons.error_outline,
      message: failureMessage(failure, l10n),
      actions: [
        FilledButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
      ],
    );
  }
}

AppFailure asFailure(Object error) =>
    error is AppFailure ? error : const UnexpectedFailure();

/// A list with pull to refresh and its loading, empty and error states.
class RefreshableList<T> extends StatelessWidget {
  const RefreshableList({
    required this.value,
    required this.onRefresh,
    required this.isEmpty,
    required this.empty,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  final AsyncValue<T> value;
  final Future<Object?> Function() onRefresh;
  final bool Function(T data) isEmpty;
  final Widget empty;
  final int Function(T data) itemCount;
  final Widget Function(BuildContext context, T data, int index) itemBuilder;

  Future<void> _refresh(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await onRefresh();
    } catch (error) {
      // The old list stays on screen, so a short message is enough.
      if (value.hasValue) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!value.hasValue) {
      return value.hasError && !value.isLoading
          ? ErrorView(error: value.error!, onRetry: () => _refresh(context))
          : const Center(child: CircularProgressIndicator());
    }
    final data = value.requireValue;
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: isEmpty(data)
          // Scrollable, so that pull to refresh also works when empty.
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [SliverFillRemaining(child: empty)],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Spacing.md),
              itemCount: itemCount(data),
              separatorBuilder: (_, _) => const SizedBox(height: Spacing.md),
              itemBuilder: (context, index) =>
                  itemBuilder(context, data, index),
            ),
    );
  }
}
