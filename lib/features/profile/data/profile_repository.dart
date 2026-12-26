import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(),
);

/// Every method throws an [AppFailure] when it fails.
abstract interface class ProfileRepository {
  /// Null when the user has not chosen a nickname yet.
  Future<String?> fetchNickname(String userId);

  Future<void> saveNickname(String userId, String nickname);
}

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<String?> fetchNickname(String userId) => guardSupabase(() async {
    final row = await _client
        .from('profiles')
        .select('nickname')
        .eq('id', userId)
        .single();
    return row['nickname'] as String?;
  });

  @override
  Future<void> saveNickname(String userId, String nickname) =>
      guardSupabase(() async {
        try {
          final updated = await _client
              .from('profiles')
              .update({'nickname': nickname})
              .eq('id', userId)
              .select('id');
          // RLS does not raise an error: it simply changes no rows.
          if (updated.isEmpty) throw const PermissionFailure();
        } on PostgrestException catch (error) {
          throw nicknameFailure(error) ?? error;
        }
      });
}

/// Explains which nickname rule the database refused, if it was one.
AppFailure? nicknameFailure(PostgrestException error) => switch (error.code) {
  '23505' => const ValidationFailure(ValidationReason.nicknameTaken),
  '23514' when error.message.contains('profiles_nickname_reserved') =>
    const ValidationFailure(ValidationReason.nicknameReserved),
  '23514' => const ValidationFailure(ValidationReason.nicknameInvalid),
  _ => null,
};
