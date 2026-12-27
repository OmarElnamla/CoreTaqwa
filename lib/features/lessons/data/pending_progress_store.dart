import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/settings_store.dart';
import '../domain/watch_tracker.dart';

final pendingProgressStoreProvider = Provider(
  (ref) => PendingProgressStore(ref.watch(settingsStoreProvider)),
);

/// Played seconds of one lesson that the server does not have yet.
typedef UnsavedLesson = ({String videoId, List<PlayedRange> ranges});

/// Keeps unsaved progress on the device, so closing the app offline loses
/// nothing.
///
/// The video length is not kept, because YouTube limits storing it. The player
/// reports it again when the lesson is opened.
class PendingProgressStore {
  PendingProgressStore(this._settings);

  final SettingsStore _settings;

  /// By lesson ID. Empty when the stored progress belongs to another user.
  Map<String, UnsavedLesson> read(String userId) {
    final text = _settings.read(SettingKey.pendingProgress);
    if (text == null) return {};
    try {
      final stored = jsonDecode(text) as Map<String, dynamic>;
      if (stored['user'] != userId) return {};
      return {
        for (final MapEntry(:key, :value)
            in (stored['lessons'] as Map<String, dynamic>).entries)
          key: (
            videoId: (value as Map<String, dynamic>)['video'] as String,
            ranges: [
              for (final range in value['ranges'] as List<dynamic>)
                (
                  start: (range as List<dynamic>)[0] as int,
                  end: range[1] as int,
                ),
            ],
          ),
      };
    } on Object {
      // Damaged text must not stop the app from opening lessons.
      return {};
    }
  }

  Future<void> write(String userId, Map<String, UnsavedLesson> lessons) async {
    final text = jsonEncode({
      'user': userId,
      'lessons': {
        for (final MapEntry(:key, :value) in lessons.entries)
          key: {
            'video': value.videoId,
            'ranges': [
              for (final range in value.ranges) [range.start, range.end],
            ],
          },
      },
    });
    if (text != _settings.read(SettingKey.pendingProgress)) {
      await _settings.write(SettingKey.pendingProgress, text);
    }
  }
}
