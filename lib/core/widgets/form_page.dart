import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../errors/app_failure.dart';
import '../errors/failure_message.dart';
import '../theme/tokens.dart';
import 'state_views.dart';

/// A scrolling page for forms. Stays readable on wide screens.
class FormPage extends StatelessWidget {
  const FormPage({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
          // Not a ListView: it drops rows that scroll out of view, and a dropped
          // form field would no longer be validated.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.sm,
              Spacing.md,
              Spacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.md,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shows a spinner and ignores taps while an action runs.
class BusyButton extends StatelessWidget {
  const BusyButton({
    required this.label,
    required this.busy,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool busy;

  /// Null turns the button off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? SizedBox.square(
            dimension: Spacing.lg,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: AppLocalizations.of(context).commonLoading,
            ),
          )
        : Text(label),
  );
}

/// Why the last action failed. Read aloud by screen readers.
class FailureText extends StatelessWidget {
  const FailureText(this.failure, {super.key});

  final AppFailure failure;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: Radii.md,
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Text(
            failureMessage(failure, AppLocalizations.of(context)),
            style: TextStyle(color: colors.onErrorContainer),
          ),
        ),
      ),
    );
  }
}

/// Shared behaviour for screens with a submit button: one action at a time,
/// and the failure kept for display.
mixin SubmitState<T extends StatefulWidget> on State<T> {
  bool busy = false;
  AppFailure? failure;

  /// Runs [action]. Returns true if it succeeded and the screen still exists.
  Future<bool> submit(Future<void> Function() action) async {
    if (busy) return false;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => failure = asFailure(error));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    return mounted;
  }

  void showFailure(AppFailure value) => setState(() => failure = value);
}
