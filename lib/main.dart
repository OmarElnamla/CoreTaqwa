import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/settings/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (font, file) in [
      ('IBM Plex Sans Arabic', 'OFL'),
      ('Amiri', 'OFL-Amiri'),
      ('Aref Ruqaa', 'OFL-ArefRuqaa'),
      ('Reem Kufi', 'OFL-ReemKufi'),
    ]) {
      final license = await rootBundle.loadString('assets/fonts/$file.txt');
      yield LicenseEntryWithLineBreaks([font], license);
    }
  });
  final settings = await DeviceSettingsStore.open();
  runApp(
    ProviderScope(
      overrides: [settingsStoreProvider.overrideWithValue(settings)],
      // Errors are shown with a retry button instead of retried silently.
      retry: (_, _) => null,
      child: const CoreTaqwaApp(),
    ),
  );
}
