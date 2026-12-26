import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/language.dart';
import '../../../core/settings/theme_mode.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Used in onboarding and in Settings.
class LanguageSelector extends ConsumerWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<AppLanguage>(
      segments: [
        ButtonSegment(
          value: AppLanguage.arabic,
          label: Text(l10n.languageArabic),
        ),
        ButtonSegment(
          value: AppLanguage.english,
          label: Text(l10n.languageEnglish),
        ),
      ],
      selected: {ref.watch(languageProvider)},
      onSelectionChanged: (selection) =>
          ref.read(languageProvider.notifier).choose(selection.single),
    );
  }
}

class ThemeSelector extends ConsumerWidget {
  const ThemeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<ThemeMode>(
      segments: [
        ButtonSegment(
          value: ThemeMode.system,
          label: Text(l10n.settingsThemeSystem),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          label: Text(l10n.settingsThemeLight),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          label: Text(l10n.settingsThemeDark),
        ),
      ],
      selected: {ref.watch(themeModeProvider)},
      onSelectionChanged: (selection) =>
          ref.read(themeModeProvider.notifier).choose(selection.single),
    );
  }
}
