import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/feedback.dart';

final feedbackRepositoryProvider = Provider<FeedbackRepository>(
  (ref) => SupabaseFeedbackRepository(),
);

/// Every method throws an [AppFailure] when it fails.
abstract interface class FeedbackRepository {
  Future<void> send(FeedbackKind kind, String body);

  /// Messages that no admin finished yet, the oldest first. Only for admins.
  Future<List<AppFeedback>> fetchOpen({
    required int offset,
    required int limit,
  });

  Future<void> finish(String id);
}

class SupabaseFeedbackRepository implements FeedbackRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<void> send(FeedbackKind kind, String body) => guardSupabase(() async {
    try {
      await _client.rpc<void>(
        'send_feedback',
        params: {'p_kind': kind.name, 'p_body': body.trim()},
      );
    } on PostgrestException catch (error) {
      if (error.code != 'CT006') rethrow;
      throw const ValidationFailure(ValidationReason.feedbackLimit);
    }
  });

  @override
  Future<List<AppFeedback>> fetchOpen({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('app_feedback')
        .select('id, kind, body, created_at')
        .isFilter('done_at', null)
        .order('created_at', ascending: true)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        AppFeedback(
          id: row['id'] as String,
          kind: FeedbackKind.values.byName(row['kind'] as String),
          body: row['body'] as String,
          sentAt: DateTime.parse(row['created_at'] as String).toLocal(),
        ),
    ];
  });

  @override
  Future<void> finish(String id) => guardSupabase(
    () => _client.rpc<void>('finish_feedback', params: {'p_id': id}),
  );
}
