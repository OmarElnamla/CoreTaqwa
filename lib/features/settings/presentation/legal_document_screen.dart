import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/links/links.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/legal_document.dart';

enum LegalPage { privacy, terms }

typedef _Source = ({LegalPage page, String language});

/// The files are part of the app, so they also open offline.
final _legalTextProvider = FutureProvider.family<String, _Source>(
  (ref, source) => rootBundle.loadString(
    'assets/legal/${source.page.name}_${source.language}.txt',
  ),
);

/// Shows the privacy policy or the terms in the language of the app.
class LegalDocumentScreen extends ConsumerWidget {
  const LegalDocumentScreen({required this.page, super.key});

  final LegalPage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = ref.watch(
      _legalTextProvider((
        page: page,
        language: Localizations.localeOf(context).languageCode,
      )),
    );
    final document = switch (text.value) {
      final value? => LegalDocument.parse(
        value,
        support: Env.supportEmail.isEmpty
            // Release builds without an address do not start.
            ? Env.missingSupportEmail
            : Env.supportEmail,
      ),
      null => null,
    };
    return FormPage(
      title: switch (page) {
        LegalPage.privacy => l10n.legalPrivacy,
        LegalPage.terms => l10n.legalTerms,
      },
      children: [
        if (document == null)
          const Center(child: CircularProgressIndicator())
        else
          for (final block in document.blocks) _BlockView(block: block),
      ],
    );
  }
}

class _BlockView extends ConsumerWidget {
  const _BlockView({required this.block});

  final LegalBlock block;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (block) {
    LegalHeading(:final text) => Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
    LegalParagraph(:final text) => Text(text),
    LegalItem(:final text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.sm,
      children: [
        const ExcludeSemantics(child: Text('•')),
        Expanded(child: Text(text)),
      ],
    ),
    LegalLink(:final text, :final address) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () => openLink(context, ref, address),
        child: Text(text),
      ),
    ),
  };
}
