import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  AppLanguage resolve(String? saved, List<String> device) =>
      AppLanguage.resolve(
        saved: saved,
        deviceLocales: [for (final code in device) Locale(code)],
      );

  group('first launch', () {
    test('follows an Arabic device', () {
      expect(resolve(null, ['ar', 'en']), AppLanguage.arabic);
    });
    test('follows an English device', () {
      expect(resolve(null, ['en', 'ar']), AppLanguage.english);
    });
    test('ignores the region', () {
      final language = AppLanguage.resolve(
        saved: null,
        deviceLocales: const [Locale('ar', 'EG')],
      );
      expect(language, AppLanguage.arabic);
    });
    test('uses the next supported device language', () {
      expect(resolve(null, ['fr', 'ar']), AppLanguage.arabic);
    });
    test('falls back to English', () {
      expect(resolve(null, ['fr']), AppLanguage.english);
      expect(resolve(null, []), AppLanguage.english);
    });
  });

  test('a saved choice wins over the device', () {
    expect(resolve('en', ['ar']), AppLanguage.english);
  });
  test('an unknown saved value is ignored', () {
    expect(resolve('xx', ['ar']), AppLanguage.arabic);
  });

  test('the choice is remembered after a restart', () async {
    final store = FakeSettingsStore();
    ProviderContainer launch() {
      final container = ProviderContainer(
        overrides: [
          settingsStoreProvider.overrideWithValue(store),
          deviceLocalesProvider.overrideWithValue(const [Locale('en')]),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final first = launch();
    expect(first.read(languageProvider), AppLanguage.english);
    await first.read(languageProvider.notifier).choose(AppLanguage.arabic);
    expect(first.read(languageProvider), AppLanguage.arabic);

    expect(launch().read(languageProvider), AppLanguage.arabic);
  });

  test('both languages have the same texts, none empty', () {
    Map<String, Object?> load(String code) =>
        jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
            as Map<String, Object?>;
    final en = load('en')..removeWhere((key, _) => key.startsWith('@'));
    final ar = load('ar')..removeWhere((key, _) => key.startsWith('@'));
    expect(ar.keys.toSet(), en.keys.toSet());
    expect([...en.values, ...ar.values], everyElement(isNotEmpty));
  });
}
