import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/certificate_repository.dart';
import '../domain/certificate.dart';

/// Tells whether a certificate is real, and what it says.
class CheckCertificateScreen extends ConsumerStatefulWidget {
  const CheckCertificateScreen({super.key});

  @override
  ConsumerState<CheckCertificateScreen> createState() =>
      _CheckCertificateScreenState();
}

class _CheckCertificateScreenState extends ConsumerState<CheckCertificateScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  CheckedCertificate? _found;
  var _isChecked = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isChecked = false);
    late final CheckedCertificate? found;
    final done = await submit(
      () async => found = await ref
          .read(certificateRepositoryProvider)
          .check(_code.text),
    );
    if (done) {
      setState(() {
        _found = found;
        _isChecked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormPage(
      title: l10n.checkTitle,
      children: [
        Text(l10n.checkIntro),
        Form(
          key: _form,
          child: TextFormField(
            controller: _code,
            enabled: !busy,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            maxLength: 20,
            decoration: InputDecoration(
              labelText: l10n.checkCode,
              counterText: '',
            ),
            validator: (value) => requiredText(value, l10n),
            // The answer belongs to the code that was checked.
            onChanged: (_) => setState(() => _isChecked = false),
            onFieldSubmitted: (_) => _check(),
          ),
        ),
        if (failure case final failure?) FailureText(failure),
        BusyButton(label: l10n.checkButton, busy: busy, onPressed: _check),
        if (_isChecked) Semantics(liveRegion: true, child: _Answer(_found)),
      ],
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.found);

  final CheckedCertificate? found;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final found = this.found;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Row(
              spacing: Spacing.sm,
              children: [
                Icon(
                  found == null
                      ? Icons.cancel_outlined
                      : Icons.verified_outlined,
                  color: found == null
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
                Expanded(
                  child: Text(
                    found == null ? l10n.checkNotFound : l10n.checkFound,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (found == null)
              Text(l10n.checkNotFoundHelp)
            else ...[
              Text(found.name, style: theme.textTheme.titleLarge),
              CourseText(found.courseTitle, isArabic: found.isArabic),
              Text(l10n.courseBy(found.creatorNickname)),
              Text(
                MaterialLocalizations.of(context)
                    .formatFullDate(found.date.toLocal()),
              ),
              Text(l10n.checkCompare, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
