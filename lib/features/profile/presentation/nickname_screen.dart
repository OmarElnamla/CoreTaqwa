import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_fields.dart';
import '../domain/nickname.dart';
import 'nickname_controller.dart';

/// Loads the current nickname first, so the field starts with it.
class NicknameScreen extends ConsumerWidget {
  const NicknameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(nicknameControllerProvider)) {
      AsyncData(:final value) => _NicknameForm(current: value),
      AsyncError(:final error, isLoading: false) => Scaffold(
        appBar: AppBar(title: Text(l10n.nicknameTitle)),
        body: ErrorView(
          error: error,
          onRetry: () => ref.invalidate(nicknameControllerProvider),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text(l10n.nicknameTitle)),
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.commonLoading),
        ),
      ),
    };
  }
}

class _NicknameForm extends ConsumerStatefulWidget {
  const _NicknameForm({required this.current});

  final String? current;

  @override
  ConsumerState<_NicknameForm> createState() => _NicknameFormState();
}

class _NicknameFormState extends ConsumerState<_NicknameForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  late final _nickname = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).nicknameSaved;
    final saved = await submit(
      () => ref
          .read(nicknameControllerProvider.notifier)
          .save(_nickname.text.trim()),
    );
    if (!saved || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
    context.go(Routes.profile);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: FormPage(
        title: l10n.nicknameTitle,
        children: [
          Text(l10n.nicknameIntro),
          TextFormField(
            controller: _nickname,
            maxLength: Nickname.maxLength,
            decoration: InputDecoration(
              labelText: l10n.nicknameTitle,
              helperText: l10n.nicknameRules,
              prefixIcon: const Icon(Icons.badge_outlined),
            ),
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _save(),
            validator: (value) =>
                reasonText(context, Nickname.validate(value ?? '')),
          ),
          const EmailHiddenNote(),
          if (failure case final failure?) FailureText(failure),
          BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          if (widget.current == null)
            TextButton(
              onPressed: busy ? null : () => context.go(Routes.profile),
              child: Text(l10n.commonLater),
            ),
        ],
      ),
    );
  }
}
