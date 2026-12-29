import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';

final helpRepositoryProvider = Provider<HelpRepository>(
  (ref) => SupabaseHelpRepository(),
);

/// The help assistant. Every method throws an [AppFailure] when it fails.
abstract interface class HelpRepository {
  /// The most characters the server accepts.
  static const maxQuestion = 500;

  /// Asks one question about the app. Null means that the assistant does not
  /// know. Nothing is saved.
  Future<String?> ask(String question);

  /// Tells the admins that something is wrong with an answer.
  Future<void> report({
    required String question,
    required String answer,
    required String details,
  });
}

class SupabaseHelpRepository implements HelpRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<String?> ask(String question) => guardSupabase(() async {
    try {
      final response = await _client.functions.invoke(
        'answer-question',
        body: {'question': question.trim()},
      );
      return (response.data as Map<String, dynamic>)['answer'] as String?;
    } on FunctionException catch (error) {
      throw helpFailure(error);
    }
    // A little longer than the server allows itself.
  }, timeout: const Duration(seconds: 60));

  @override
  Future<void> report({
    required String question,
    required String answer,
    required String details,
  }) => guardSupabase(
    () => _client.from('reports').insert({
      'reason': 'ai',
      'details': '${details.trim()}\n\n? ${question.trim()}\n\n$answer',
    }),
  );
}

@visibleForTesting
AppFailure helpFailure(FunctionException error) {
  final details = error.details;
  return switch (details is Map ? details['problem'] : null) {
    'limit_reached' => const ValidationFailure(ValidationReason.helpLimit),
    'not_logged_in' => const SessionExpiredFailure(),
    _ when error.status == 401 => const SessionExpiredFailure(),
    // Also when the function is not installed or has no key yet.
    _ => const ValidationFailure(ValidationReason.helpUnavailable),
  };
}
