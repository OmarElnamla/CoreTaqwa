import 'dart:math';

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
              Center(child: IconBadge(icon)),
              const SizedBox(height: Spacing.lg),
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

/// A large icon in a soft circle.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Icon(icon, size: Sizes.icon, color: colors.onPrimaryContainer),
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
    this.header,
    this.isDivided = false,
    super.key,
  });

  /// Scrolls with the list and stays in every state.
  final Widget? header;

  /// Thin lines between full-width rows, instead of space between cards.
  final bool isDivided;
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _build(context, constraints.maxWidth),
  );

  int _columns(BuildContext context, double width) =>
      isDivided && Layout.isWide(context, width) ? 2 : 1;

  /// Cards never get wider than this.
  static const _maxCardWidth = 720.0;

  /// Rows are two next to each other where there is room.
  Widget _row(BuildContext context, T data, int row, int columns) {
    if (columns == 1) return itemBuilder(context, data, row);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = row * columns; i < (row + 1) * columns; i++)
          Expanded(
            child: i < itemCount(data)
                ? itemBuilder(context, data, i)
                : const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _build(BuildContext context, double width) => RefreshIndicator(
    onRefresh: () => _refresh(context),
    child: CustomScrollView(
      // Scrollable, so that pull to refresh also works on a short list.
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (header case final header?) SliverToBoxAdapter(child: header),
        if (value.hasValue && !isEmpty(value.requireValue))
          SliverSafeArea(
            top: false,
            minimum: isDivided
                ? const EdgeInsets.only(bottom: Spacing.md)
                : EdgeInsets.symmetric(
                    vertical: Spacing.md,
                    horizontal: max(Spacing.md, (width - _maxCardWidth) / 2),
                  ),
            sliver: SliverList.separated(
              itemCount:
                  (itemCount(value.requireValue) / _columns(context, width))
                      .ceil(),
              separatorBuilder: (_, _) => isDivided
                  ? const Divider(
                      height: 1,
                      indent: Spacing.md,
                      endIndent: Spacing.md,
                    )
                  : const SizedBox(height: Spacing.md),
              itemBuilder: (context, index) => _row(
                context,
                value.requireValue,
                index,
                _columns(context, width),
              ),
            ),
          )
        else
          SliverFillRemaining(
            hasScrollBody: false,
            child: value.hasValue
                ? empty
                : value.hasError && !value.isLoading
                ? ErrorView(
                    error: value.error!,
                    onRetry: () => _refresh(context),
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
      ],
    ),
  );
}
