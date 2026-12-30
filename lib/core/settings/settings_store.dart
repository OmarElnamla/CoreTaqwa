import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small settings kept on this device.
abstract interface class SettingsStore {
  String? read(SettingKey key);
  Future<void> write(SettingKey key, String value);
}

enum SettingKey {
  language,
  themeMode,
  onboardingDone,
  pendingProgress,
  reminders,
}

class DeviceSettingsStore implements SettingsStore {
  DeviceSettingsStore._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static Future<DeviceSettingsStore> open() async => DeviceSettingsStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: SharedPreferencesWithCacheOptions(
        allowList: {for (final key in SettingKey.values) key.name},
      ),
    ),
  );

  @override
  String? read(SettingKey key) => _prefs.getString(key.name);

  @override
  Future<void> write(SettingKey key, String value) =>
      _prefs.setString(key.name, value);
}

/// Opened in `main` before the first frame, so the app never starts in the
/// wrong language or theme.
final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => throw UnimplementedError('Overridden in main()'),
);
