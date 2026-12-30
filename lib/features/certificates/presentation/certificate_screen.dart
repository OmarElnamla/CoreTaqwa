import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/certificates/certificate_sharer.dart';
import '../../../core/certificates/certificate_view.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/certificate_repository.dart';
import '../domain/certificate.dart';
import 'certificate_providers.dart';

/// Shows a certificate, or asks for the name first.
class CertificateScreen extends ConsumerWidget {
  const CertificateScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final certificate = ref.watch(certificateProvider(courseId));
    if (certificate.value case final certificate?) {
      return _Shown(certificate: certificate);
    }
    final progress = ref.watch(certificateProgressProvider(courseId));
    final error = certificate.error ?? progress.error;
    if (certificate.hasValue) {
      if (progress.value case final progress?
          when progress.passed == progress.total) {
        return _NameForm(courseId: courseId);
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.certificateTitle)),
      body: certificate.isLoading || progress.isLoading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? ErrorView(
              error: error,
              onRetry: () => ref
                ..invalidate(certificateProvider(courseId))
                ..invalidate(certificateProgressProvider(courseId)),
            )
          : MessageView(
              icon: Icons.workspace_premium_outlined,
              message: l10n.certificateUnavailable,
            ),
    );
  }
}

class _NameForm extends ConsumerStatefulWidget {
  const _NameForm({required this.courseId});

  final String courseId;

  @override
  ConsumerState<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends ConsumerState<_NameForm> with SubmitState {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    if (!_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final confirmed = await showConfirmation(
      context,
      title: l10n.certificateConfirmTitle,
      body: l10n.certificateConfirmBody(name),
      confirm: l10n.certificateConfirm,
    );
    if (!confirmed || !mounted) return;
    final done = await submit(
      () =>
          ref.read(certificateRepositoryProvider).claim(widget.courseId, name),
    );
    if (!done || !mounted) return;
    ref
      ..invalidate(certificateProvider(widget.courseId))
      ..invalidate(ownCertificatesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormPage(
      title: l10n.certificateTitle,
      children: [
        Text(l10n.certificateNameIntro),
        Form(
          key: _form,
          child: TextFormField(
            controller: _name,
            enabled: !busy,
            autofillHints: const [AutofillHints.name],
            textCapitalization: TextCapitalization.words,
            inputFormatters: const [TextLimit(Certificate.maxName)],
            decoration: InputDecoration(labelText: l10n.certificateName),
            validator: (value) =>
                (value ?? '').trim().runes.length < Certificate.minName
                ? l10n.certificateNameInvalid
                : null,
            onFieldSubmitted: (_) => _claim(),
          ),
        ),
        if (failure case final failure?) FailureText(failure),
        BusyButton(label: l10n.certificateGet, busy: busy, onPressed: _claim),
      ],
    );
  }
}

class _Shown extends ConsumerStatefulWidget {
  const _Shown({required this.certificate});

  final Certificate certificate;

  @override
  ConsumerState<_Shown> createState() => _ShownState();
}

class _ShownState extends ConsumerState<_Shown> with SubmitState {
  final _picture = GlobalKey();

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final done = await submit(() async {
      try {
        final boundary =
            _picture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await ref.read(certificateSharerProvider)(
          await certificatePng(boundary),
          origin,
        );
      } on Exception {
        throw const UnexpectedFailure();
      }
    });
    if (!done) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.certificateNotShared)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = widget.certificate.text;
    final code = certificateCodeText(widget.certificate.code);
    return FormPage(
      title: l10n.certificateTitle,
      children: [
        Semantics(
          label: l10n.certificateLabel(text.name, text.courseTitle),
          image: true,
          excludeSemantics: true,
          child: CertificateView(
            design: widget.certificate.design,
            text: text,
            code: code,
            pictureKey: _picture,
          ),
        ),
        Text(l10n.certificateCodeHelp),
        SelectableText(
          code,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        BusyButton(label: l10n.certificateShare, busy: busy, onPressed: _share),
      ],
    );
  }
}
