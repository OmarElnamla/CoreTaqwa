import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/language.dart';
import '../core/settings/theme_mode.dart';
import '../core/theme/app_theme.dart';
import '../features/study/presentation/reminder_controller.dart';
import '../l10n/generated/app_localizations.dart';
import 'router.dart';

class CoreTaqwaApp extends ConsumerWidget {
  const CoreTaqwaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Works in the background as long as the app is open.
    ref.listen(reminderControllerProvider, (_, _) {});
    final language = ref.watch(languageProvider);
    final isArabic = language == AppLanguage.arabic;
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      routerConfig: ref.watch(routerProvider),
      // The locale also sets the text direction, right to left for Arabic.
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: AppTheme.build(Brightness.light, isArabic: isArabic),
      darkTheme: AppTheme.build(Brightness.dark, isArabic: isArabic),
      themeMode: ref.watch(themeModeProvider),
    );
  }
}
