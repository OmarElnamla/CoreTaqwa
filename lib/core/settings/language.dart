import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_store.dart';

enum AppLanguage {
  arabic(Locale('ar')),
  english(Locale('en'));

  const AppLanguage(this.locale);

  final Locale locale;

  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.locale.languageCode == code) return language;
    }
    return null;
  }

  /// The saved choice wins. Otherwise the first device language the app
  /// supports, and English if there is none.
  static AppLanguage resolve({
    required String? saved,
    required List<Locale> deviceLocales,
  }) {
    final chosen = fromCode(saved);
    if (chosen != null) return chosen;
    for (final locale in deviceLocales) {
      final match = fromCode(locale.languageCode);
      if (match != null) return match;
    }
    return english;
  }
}

final deviceLocalesProvider = Provider<List<Locale>>(
  (ref) => PlatformDispatcher.instance.locales,
);

final languageProvider = NotifierProvider<LanguageNotifier, AppLanguage>(
  LanguageNotifier.new,
);

class LanguageNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => AppLanguage.resolve(
    saved: ref.watch(settingsStoreProvider).read(SettingKey.language),
    deviceLocales: ref.watch(deviceLocalesProvider),
  );

  Future<void> choose(AppLanguage language) async {
    state = language;
    await ref
        .read(settingsStoreProvider)
        .write(SettingKey.language, language.locale.languageCode);
  }
}
