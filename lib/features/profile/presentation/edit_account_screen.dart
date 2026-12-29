import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_fields.dart';
import '../data/profile_repository.dart';
import '../domain/nickname.dart';
import '../domain/profile.dart';
import 'nickname_controller.dart';
import 'picture_tile.dart';
import 'profile_providers.dart';

/// Picture, nickname, bio, link, and whether others see the email.
class EditAccountScreen extends ConsumerWidget {
  const EditAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(authControllerProvider);
    return switch (ref.watch(ownProfileProvider)) {
      AsyncData(value: final profile?) when status is Registered =>
        _AccountForm(user: status, profile: profile),
      AsyncError(:final error, isLoading: false) => Scaffold(
        appBar: AppBar(title: Text(l10n.accountEdit)),
        body: ErrorView(
          error: error,
          onRetry: () => ref.invalidate(ownProfileProvider),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text(l10n.accountEdit)),
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.commonLoading),
        ),
      ),
    };
  }
}

class _AccountForm extends ConsumerStatefulWidget {
  const _AccountForm({required this.user, required this.profile});

  final Registered user;
  final OwnProfile profile;

  @override
  ConsumerState<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<_AccountForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  late final _nickname = TextEditingController(text: widget.profile.nickname);
  late final _bio = TextEditingController(text: widget.profile.bio);
  late final _link = TextEditingController(text: widget.profile.link);
  late var _showsEmail = widget.profile.showsEmail;

  @override
  void dispose() {
    _nickname.dispose();
    _bio.dispose();
    _link.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _nickname.text != (widget.profile.nickname ?? '') ||
      _bio.text != widget.profile.bio ||
      _link.text != (widget.profile.link ?? '') ||
      _showsEmail != widget.profile.showsEmail;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).accountSaved;
    final userId = widget.user.userId;
    final link = OwnProfile.linkFrom(_link.text)!;
    final saved = await submit(
      () => ref
          .read(profileRepositoryProvider)
          .saveProfile(
            userId,
            OwnProfile(
              nickname: _nickname.text.trim(),
              bio: _bio.text.trim(),
              link: link.isEmpty ? null : link,
              showsEmail: _showsEmail,
            ),
          ),
    );
    if (!saved || !mounted) return;
    ref
      ..invalidate(ownProfileProvider)
      ..invalidate(nicknameControllerProvider)
      ..invalidate(publicProfileProvider(userId));
    messenger.showSnackBar(SnackBar(content: Text(message)));
    context.go(Routes.profile);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.accountEdit,
          children: [
            PictureTile(userId: widget.user.userId),
            TextFormField(
              controller: _nickname,
              maxLength: Nickname.maxLength,
              decoration: InputDecoration(
                labelText: l10n.nicknameTitle,
                helperText: l10n.nicknameRules,
                helperMaxLines: 3,
                errorMaxLines: 3,
              ),
              autocorrect: false,
              validator: (value) =>
                  reasonText(context, Nickname.validate(value ?? '')),
            ),
            TextFormField(
              controller: _bio,
              maxLength: OwnProfile.maxBio,
              inputFormatters: const [TextLimit(OwnProfile.maxBio)],
              buildCounter: textLimitCounter(_bio, OwnProfile.maxBio),
              keyboardType: TextInputType.multiline,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: l10n.accountBio,
                helperText: l10n.accountBioHelp,
                helperMaxLines: 3,
                alignLabelWithHint: true,
              ),
            ),
            TextFormField(
              controller: _link,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.accountLink,
                helperText: l10n.accountLinkHelp,
                helperMaxLines: 3,
                errorMaxLines: 3,
              ),
              validator: (value) => OwnProfile.linkFrom(value ?? '') == null
                  ? l10n.accountLinkInvalid
                  : null,
            ),
            SwitchListTile(
              value: _showsEmail,
              onChanged: busy
                  ? null
                  : (value) => setState(() => _showsEmail = value),
              title: Text(l10n.accountShowEmail),
              subtitle: Text(
                _showsEmail
                    // The address reads left to right inside Arabic too.
                    ? l10n.accountEmailShown('\u2068${widget.user.email}\u2069')
                    : l10n.authEmailHidden,
              ),
              contentPadding: EdgeInsets.zero,
            ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
