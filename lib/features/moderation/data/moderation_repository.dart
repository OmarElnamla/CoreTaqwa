import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../creator/domain/creator_application.dart';
import '../domain/moderation.dart';

final moderationRepositoryProvider = Provider<ModerationRepository>(
  (ref) => SupabaseModerationRepository(),
);

/// Every method throws an [AppFailure] when it fails.
abstract interface class ModerationRepository {
  // For every learner.

  Future<void> report(String courseId, ReportReason reason, String details);
  Future<void> block(String creatorId);
  Future<void> unblock(String creatorId);
  Future<List<BlockedCreator>> fetchBlocked({
    required int offset,
    required int limit,
  });

  /// Whether the user's own courses go live without a review.
  Future<bool> isTrusted();

  // For admins. The server refuses everyone else.

  /// Only decides which screens to show.
  Future<bool> isAdmin();

  /// Oldest submission first.
  Future<List<PendingCourse>> fetchQueue({
    required int offset,
    required int limit,
  });

  /// Open reports, with those of one course together.
  Future<List<Report>> fetchReports({required int offset, required int limit});

  /// [submittedAt] is the submission the admin looked at. Fails with
  /// [ValidationReason.courseChanged] if it is no longer the current one, and
  /// with [ValidationReason.closingPassed] if the course would be closed.
  Future<void> approve(String courseId, {required String submittedAt});
  Future<void> reject(
    String courseId, {
    required String submittedAt,
    required String reason,
  });

  /// Takes down a published course and closes its open reports.
  Future<void> remove(String courseId, String reason);
  Future<void> dismissReport(String id);

  /// Removes a review and closes the reports about it.
  Future<void> removeReview(String courseId, String userId);
  Future<String?> fetchCreatorEmail(String creatorId);
  Future<void> removePicture(String userId);

  /// Deletes the picture, bio and link, hides the email and closes the reports
  /// about the profile.
  Future<void> clearProfile(String userId);

  /// People whose courses go live without a review, the newest first.
  Future<List<TrustedAccount>> fetchTrusted({
    required int offset,
    required int limit,
  });

  /// Fails with [ValidationReason.accountNotFound] if nobody has [nickname].
  Future<void> trust(String nickname);
  Future<void> stopTrusting(String userId);

  /// Applications to make courses, the oldest first.
  Future<List<PendingApplication>> fetchApplications({
    required int offset,
    required int limit,
  });

  /// Approves when [refusal] is null. Fails with
  /// [ValidationReason.applicationChanged] if [application] is outdated.
  Future<void> decideApplication(
    CreatorApplication application, {
    String? refusal,
  });
}

class SupabaseModerationRepository implements ModerationRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<void> report(String courseId, ReportReason reason, String details) =>
      guardSupabase(() async {
        try {
          await _client.from('reports').insert({
            'course_id': courseId,
            'reason': reason.name,
            'details': details.trim(),
          });
        } on PostgrestException catch (error) {
          if (error.code != '23505') rethrow;
          throw const ValidationFailure(ValidationReason.alreadyReported);
        }
      });

  @override
  Future<void> block(String creatorId) => guardSupabase(() async {
    try {
      await _client.from('blocked_creators').insert({'creator_id': creatorId});
    } on PostgrestException catch (error) {
      // Already blocked is what the user wanted.
      if (error.code != '23505') rethrow;
    }
  });

  @override
  Future<void> unblock(String creatorId) => guardSupabase(
    // RLS limits this to the user's own blocks.
    () => _client.from('blocked_creators').delete().eq('creator_id', creatorId),
  );

  @override
  Future<List<BlockedCreator>> fetchBlocked({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('blocked_creators')
        // Two columns point to profiles, so the right one is named.
        .select(
          'creator_id, '
          'creator:profiles!blocked_creators_creator_id_fkey(nickname)',
        )
        .order('created_at', ascending: false)
        .order('creator_id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        BlockedCreator(
          id: row['creator_id'] as String,
          nickname: _nickname(row['creator']),
        ),
    ];
  });

  @override
  Future<bool> isAdmin() =>
      guardSupabase(() => _client.rpc<bool>('am_i_admin'));

  @override
  Future<bool> isTrusted() =>
      guardSupabase(() => _client.rpc<bool>('am_i_trusted'));

  @override
  Future<List<TrustedAccount>> fetchTrusted({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_trusted_accounts',
      params: {'p_offset': offset, 'p_limit': limit},
    );
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        TrustedAccount(
          id: row['user_id'] as String,
          nickname: row['nickname'] as String,
        ),
    ];
  });

  @override
  Future<void> trust(String nickname) =>
      _decide('trust_nickname', {'p_nickname': nickname});

  @override
  Future<void> stopTrusting(String userId) =>
      _decide('set_trusted', {'p_user_id': userId, 'p_trusted': false});

  @override
  Future<List<PendingCourse>> fetchQueue({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('courses')
        .select(
          'id, title, language, creator:profiles!courses_creator_id_fkey(nickname)',
        )
        .eq('status', 'pending_review')
        .order('submitted_at', ascending: true)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        PendingCourse(
          id: row['id'] as String,
          title: row['title'] as String,
          isArabic: row['language'] == 'ar',
          creatorNickname: _nickname(row['creator']),
        ),
    ];
  });

  @override
  Future<List<Report>> fetchReports({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('reports')
        .select(
          'id, course_id, reason, details, review_user_id, profile_user_id, '
          'course:courses(title, language)',
        )
        .eq('status', 'open')
        .order('course_id', ascending: true)
        .order('created_at', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        Report(
          id: row['id'] as String,
          courseId: row['course_id'] as String?,
          courseTitle:
              (row['course'] as Map<String, dynamic>?)?['title'] as String?,
          isArabic:
              (row['course'] as Map<String, dynamic>?)?['language'] == 'ar',
          reason: ReportReason.fromCode(row['reason'] as String),
          details: row['details'] as String,
          reviewUserId: row['review_user_id'] as String?,
          profileUserId: row['profile_user_id'] as String?,
        ),
    ];
  });

  @override
  Future<void> approve(String courseId, {required String submittedAt}) =>
      _decide('review_course', {
        'p_course_id': courseId,
        'p_approve': true,
        'p_reason': null,
        'p_submitted_at': submittedAt,
      });

  @override
  Future<void> reject(
    String courseId, {
    required String submittedAt,
    required String reason,
  }) => _decide('review_course', {
    'p_course_id': courseId,
    'p_approve': false,
    'p_reason': reason,
    'p_submitted_at': submittedAt,
  });

  @override
  Future<void> remove(String courseId, String reason) =>
      _decide('remove_course', {'p_course_id': courseId, 'p_reason': reason});

  @override
  Future<void> removeReview(String courseId, String userId) => guardSupabase(
    () => _client.rpc<void>(
      'remove_review',
      params: {'p_course_id': courseId, 'p_user_id': userId},
    ),
  );

  @override
  Future<void> dismissReport(String id) => guardSupabase(
    () => _client.rpc<void>('dismiss_report', params: {'p_report_id': id}),
  );

  @override
  Future<String?> fetchCreatorEmail(String creatorId) => guardSupabase(
    () => _client.rpc<String?>(
      'get_creator_email',
      params: {'p_user_id': creatorId},
    ),
  );

  @override
  Future<void> removePicture(String userId) => guardSupabase(
    () => _client.rpc<void>(
      'remove_profile_picture',
      params: {'p_user_id': userId},
    ),
  );

  @override
  Future<void> clearProfile(String userId) => guardSupabase(
    () => _client.rpc<void>('clear_profile', params: {'p_user_id': userId}),
  );

  @override
  Future<List<PendingApplication>> fetchApplications({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('creator_applications')
        .select('*, applicant:profiles(nickname)')
        .eq('status', 'pending')
        .order('submitted_at', ascending: true)
        .order('user_id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        PendingApplication(
          nickname: _nickname(row['applicant']),
          application: CreatorApplication.fromRow(row),
        ),
    ];
  });

  @override
  Future<void> decideApplication(
    CreatorApplication application, {
    String? refusal,
  }) => _decide('review_application', {
    'p_user_id': application.userId,
    'p_approve': refusal == null,
    'p_reason': refusal,
    'p_submitted_at': application.submittedAt,
  }, outdated: ValidationReason.applicationChanged);

  Future<void> _decide(
    String function,
    Map<String, dynamic> params, {
    ValidationReason outdated = ValidationReason.courseChanged,
  }) => guardSupabase(() async {
    try {
      await _client.rpc<void>(function, params: params);
    } on PostgrestException catch (error) {
      throw switch (error.code) {
        'CT001' => ValidationFailure(outdated),
        'CT005' => const ValidationFailure(ValidationReason.closingPassed),
        'CT008' => const ValidationFailure(ValidationReason.accountNotFound),
        _ => error,
      };
    }
  });

  static String _nickname(Object? creator) =>
      (creator as Map<String, dynamic>?)?['nickname'] as String? ?? '';
}
