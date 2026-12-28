import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/creator_repository.dart';
import '../domain/creator_application.dart';
import 'creator_providers.dart';

/// The form for people who want to make courses. After a refusal it starts
/// with the earlier answers.
class ApplyScreen extends ConsumerWidget {
  const ApplyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(myApplicationProvider);
    if (value.hasValue) return _ApplyForm(initial: value.value?.answers);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.applyTitle)),
      body: value.hasError && !value.isLoading
          ? ErrorView(
              error: value.error!,
              onRetry: () => ref.invalidate(myApplicationProvider),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

class _ApplyForm extends ConsumerStatefulWidget {
  const _ApplyForm({required this.initial});

  final ApplicationAnswers? initial;

  @override
  ConsumerState<_ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends ConsumerState<_ApplyForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  late final _initial = widget.initial;
  late final _name = TextEditingController(text: _initial?.fullName);
  late final _subject = TextEditingController(text: _initial?.subject);
  late final _motivation = TextEditingController(text: _initial?.motivation);
  late final _link = TextEditingController(text: _initial?.link);

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _motivation.dispose();
    _link.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _name.text != (_initial?.fullName ?? '') ||
      _subject.text != (_initial?.subject ?? '') ||
      _motivation.text != (_initial?.motivation ?? '') ||
      _link.text != (_initial?.link ?? '');

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final answers = ApplicationAnswers(
      fullName: _name.text,
      subject: _subject.text,
      motivation: _motivation.text,
      link: webAddress(_link.text),
    );
    final sent = await submit(
      () => ref.read(creatorRepositoryProvider).apply(answers),
    );
    if (!sent || !mounted) return;
    ref.invalidate(myApplicationProvider);
    context.go(Routes.create);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    TextFormField field(
      TextEditingController controller, {
      required String label,
      required int min,
      required int max,
      String? helper,
      bool isLong = true,
    }) => TextFormField(
      controller: controller,
      maxLength: max,
      inputFormatters: [TextLimit(max)],
      buildCounter: textLimitCounter(controller, max),
      minLines: isLong ? 3 : 1,
      maxLines: isLong ? 8 : 1,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        alignLabelWithHint: isLong,
      ),
      validator: (value) => (value ?? '').trim().runes.length < min
          ? l10n.commonMinLength(min)
          : null,
    );

    return UnsavedGuard(
      isDirty: _isDirty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.applyTitle,
          children: [
            Text(l10n.applyPrivate),
            field(
              _name,
              label: l10n.applyName,
              min: ApplicationAnswers.minName,
              max: ApplicationAnswers.maxName,
              isLong: false,
            ),
            field(
              _subject,
              label: l10n.applySubject,
              min: ApplicationAnswers.minSubject,
              max: ApplicationAnswers.maxSubject,
            ),
            field(
              _motivation,
              label: l10n.applyMotivation,
              helper: l10n.applyMotivationHelp,
              min: ApplicationAnswers.minMotivation,
              max: ApplicationAnswers.maxMotivation,
            ),
            TextFormField(
              controller: _link,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.applyLink),
              validator: (value) =>
                  (value ?? '').trim().isEmpty || webAddress(value!) != null
                  ? null
                  : l10n.applyLinkInvalid,
            ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.applySend, busy: busy, onPressed: _send),
          ],
        ),
      ),
    );
  }
}
