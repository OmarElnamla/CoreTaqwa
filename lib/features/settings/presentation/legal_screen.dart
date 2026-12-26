import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Stands in for the real privacy policy and terms until Phase 5.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormPage(
      title: l10n.legalTitle,
      children: [
        Text(l10n.legalDraftNotice),
        Text(l10n.legalStored),
        Text(l10n.legalYouTube),
        const SelectableText(
          'https://www.youtube.com/t/terms',
          textDirection: TextDirection.ltr,
        ),
      ],
    );
  }
}
