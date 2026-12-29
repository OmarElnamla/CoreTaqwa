import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../../core/widgets/account_badge.dart';
import '../domain/creator_card.dart';
import '../domain/profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(),
);

/// Every method throws an [AppFailure] when it fails.
abstract interface class ProfileRepository {
  /// Null when the user has not chosen a nickname yet.
  Future<String?> fetchNickname(String userId);

  Future<void> saveNickname(String userId, String nickname);

  Future<OwnProfile> fetchOwnProfile(String userId);

  /// Everything except the picture.
  Future<void> saveProfile(String userId, OwnProfile profile);

  /// The page of a person. Null when there is none.
  Future<PublicProfile?> fetchProfile(String userId);

  Future<void> reportProfile(String userId);

  /// Null when the server shows nothing about this user.
  Future<CreatorCard?> fetchCreatorCard(String userId);

  /// [png] replaces the signed-in user's own picture.
  Future<void> savePicture(Uint8List png);

  Future<void> removePicture(String userId);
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
      _update(userId, {'nickname': nickname});

  @override
  Future<OwnProfile> fetchOwnProfile(String userId) => guardSupabase(() async {
    final row = await _client
        .from('profiles')
        .select('nickname, bio, link, shows_email')
        .eq('id', userId)
        .single();
    return OwnProfile(
      nickname: row['nickname'] as String?,
      bio: row['bio'] as String,
      link: row['link'] as String?,
      showsEmail: row['shows_email'] as bool,
    );
  });

  @override
  Future<void> saveProfile(String userId, OwnProfile profile) =>
      _update(userId, {
        'nickname': profile.nickname,
        'bio': profile.bio,
        'link': profile.link,
        'shows_email': profile.showsEmail,
      });

  @override
  Future<PublicProfile?> fetchProfile(String userId) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_profile',
      params: {'p_user_id': userId},
    );
    if (rows.isEmpty) return null;
    final row = rows.single as Map<String, dynamic>;
    final card = creatorCardFromRow(row);
    return PublicProfile(
      nickname: row['nickname'] as String,
      bio: row['bio'] as String,
      link: row['link'] as String?,
      email: row['email'] as String?,
      picture: card.picture,
      learnerCount: card.learnerCount,
      isCreator: row['is_creator'] as bool,
      badge: card.badge,
    );
  });

  @override
  Future<void> reportProfile(String userId) => guardSupabase(
    () => _client.rpc<void>('report_profile', params: {'p_user_id': userId}),
  );

  Future<void> _update(String userId, Map<String, Object?> values) =>
      guardSupabase(() async {
        try {
          final updated = await _client
              .from('profiles')
              .update(values)
              .eq('id', userId)
              .select('id');
          // RLS does not raise an error: it simply changes no rows.
          if (updated.isEmpty) throw const PermissionFailure();
        } on PostgrestException catch (error) {
          throw nicknameFailure(error) ?? error;
        }
      });

  @override
  Future<CreatorCard?> fetchCreatorCard(String userId) =>
      guardSupabase(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_creator_card',
          params: {'p_user_id': userId},
        );
        return rows.isEmpty
            ? null
            : creatorCardFromRow(rows.single as Map<String, dynamic>);
      });

  @override
  Future<void> savePicture(Uint8List png) => guardSupabase(() async {
    try {
      // The database fills in the user, so nobody can name someone else.
      await _client.from('profile_pictures').upsert({
        'picture': base64Encode(png),
      }, onConflict: 'user_id');
    } on PostgrestException catch (error) {
      if (error.code != '23514') rethrow;
      throw const ValidationFailure(ValidationReason.pictureInvalid);
    }
  });

  @override
  Future<void> removePicture(String userId) => guardSupabase(
    () => _client.from('profile_pictures').delete().eq('user_id', userId),
  );
}

CreatorCard creatorCardFromRow(Map<String, dynamic> row) => CreatorCard(
  picture: switch (row['picture']) {
    final String picture => base64Decode(picture),
    _ => null,
  },
  learnerCount: row['learner_count'] as int,
  badge: AccountBadge.fromCode(row['badge']),
);

/// Explains which nickname rule the database refused, if it was one.
AppFailure? nicknameFailure(PostgrestException error) => switch (error.code) {
  '23505' => const ValidationFailure(ValidationReason.nicknameTaken),
  '23514' when error.message.contains('profiles_nickname_reserved') =>
    const ValidationFailure(ValidationReason.nicknameReserved),
  '23514' => const ValidationFailure(ValidationReason.nicknameInvalid),
  _ => null,
};
