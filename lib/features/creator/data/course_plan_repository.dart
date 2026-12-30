import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';
import 'creator_repository.dart';

final coursePlanRepositoryProvider = Provider<CoursePlanRepository>(
  (ref) => SupabaseCoursePlanRepository(),
);

/// The AI helper for creators. Every method throws an [AppFailure] when it
/// fails.
abstract interface class CoursePlanRepository {
  /// Sends the conversation to the AI, whose answer can change [plan]. The last
  /// of [messages] is new, and [links] are the videos that are not in the plan
  /// yet. It can take up to two minutes, and saves nothing.
  Future<ChatAnswer> chat(
    List<ChatMessage> messages, {
    required PlanLinks links,
    required bool isAppArabic,
    CoursePlan? plan,
    List<String> leftOutIds = const [],
  });

  /// Drafts a quiz for each of up to [CoursePlan.quizGroup] videos, from their
  /// titles and descriptions. A video that says too little has no questions.
  Future<Map<String, List<QuestionDraft>>> draftQuizzes(
    List<String> videoIds, {
    required bool isArabic,
    int questions = CoursePlan.usualQuestions,
    String instructions = '',
  });

  /// Drafts questions from a transcript or notes.
  Future<List<QuestionDraft>> draftQuizFromText({
    required String title,
    required String text,
    required bool isArabic,
  });

  /// Saves [plan] as a draft, completely or not at all. Returns the ID of the
  /// new course.
  Future<String> save(CoursePlan plan);

  /// Tells the admins that something is wrong with [suggestion], a text of the
  /// AI.
  Future<void> report(String suggestion, String details);
}

class SupabaseCoursePlanRepository implements CoursePlanRepository {
  static const _maxReport = 10000;

  /// The server reads no more, and needs less room for old messages.
  static const _maxMessages = 10;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<ChatAnswer> chat(
    List<ChatMessage> messages, {
    required PlanLinks links,
    required bool isAppArabic,
    CoursePlan? plan,
    List<String> leftOutIds = const [],
  }) => guardSupabase(() async {
    try {
      final response = await _client.functions.invoke(
        'course-chat',
        body: {
          'messages': [
            for (final message in messages.skip(
              max(0, messages.length - _maxMessages),
            ))
              {
                'role': message.isMine ? 'user' : 'assistant',
                'text': message.text,
              },
          ],
          'playlist_ids': links.playlistIds,
          'video_ids': links.videoIds,
          'left_out_ids': leftOutIds,
          'language': (plan?.isArabic ?? isAppArabic) ? 'ar' : 'en',
          'app_language': isAppArabic ? 'ar' : 'en',
          if (plan != null)
            'course': {
              'title': plan.title,
              'description': plan.description,
              'quiz_questions': plan.quizQuestions,
              'quiz_wishes': plan.quizWishes,
              if (plan.isTimeFixed) 'minutes': plan.minutes,
              'sections': [
                for (final section in plan.sections)
                  {
                    'title': section.title,
                    'lessons': [
                      for (final lesson in section.lessons)
                        {
                          'video_id': lesson.videoId,
                          'title': lesson.title,
                          'questions': lesson.quiz.length,
                        },
                    ],
                  },
              ],
            },
        },
      );
      return chatAnswerFromJson(response.data as Map<String, dynamic>);
    } on FunctionException catch (error) {
      throw planFailure(error);
    }
    // A little longer than the server allows itself.
  }, timeout: const Duration(seconds: 160));

  @override
  Future<Map<String, List<QuestionDraft>>> draftQuizzes(
    List<String> videoIds, {
    required bool isArabic,
    int questions = CoursePlan.usualQuestions,
    String instructions = '',
  }) async => {
    for (final (:videoId, :questions) in await _draft({
      'video_ids': videoIds,
      'questions': questions,
      if (instructions.trim().isNotEmpty) 'instructions': instructions.trim(),
      'language': isArabic ? 'ar' : 'en',
    }))
      ?videoId: questions,
  };

  @override
  Future<List<QuestionDraft>> draftQuizFromText({
    required String title,
    required String text,
    required bool isArabic,
  }) async => (await _draft({
    'title': title,
    'text': text.trim(),
    'language': isArabic ? 'ar' : 'en',
  })).single.questions;

  Future<List<DraftedQuiz>> _draft(Map<String, Object> body) =>
      guardSupabase(() async {
        try {
          final response = await _client.functions.invoke(
            'draft-quizzes',
            body: body,
          );
          return draftedQuizzesFromJson(response.data as Map<String, dynamic>);
        } on FunctionException catch (error) {
          throw switch (planFailure(error)) {
            ValidationFailure(reason: ValidationReason.planLimit) =>
              const ValidationFailure(ValidationReason.quizWriterLimit),
            final failure => failure,
          };
        }
      }, timeout: const Duration(seconds: 160));

  @override
  Future<String> save(CoursePlan plan) => guardSupabase(
    () => _client.rpc<String>(
      'create_planned_course',
      params: {
        'p_plan': {
          'title': plan.title.trim(),
          'description': plan.description.trim(),
          'language': plan.isArabic ? 'ar' : 'en',
          'minutes': plan.minutes,
          'sections': [
            for (final section in plan.sections)
              {
                'title': section.title.trim(),
                'lessons': [
                  for (final lesson in section.lessons)
                    {
                      'title': lesson.title.trim(),
                      'video_id': lesson.videoId,
                      if (lesson.quiz.isNotEmpty)
                        'quiz': quizToJson(lesson.quiz),
                    },
                ],
              },
          ],
        },
      },
    ),
  );

  @override
  Future<void> report(String suggestion, String details) => guardSupabase(() {
    // Whole characters, as the database counts them.
    final text = '${details.trim()}\n\n$suggestion'.runes;
    return _client.from('reports').insert({
      'reason': 'ai',
      'details': String.fromCharCodes(text.take(_maxReport)),
    });
  });
}

@visibleForTesting
ChatAnswer chatAnswerFromJson(Map<String, dynamic> json) => ChatAnswer(
  reply: json['reply'] as String,
  plan: json['course'] == null
      ? null
      : _planFromJson(
          json['course'] as Map<String, dynamic>,
          skipped: json['skipped'] as int,
        ),
  leftOutIds: (json['left_out_ids'] as List<dynamic>).cast(),
  newIds: (json['new_ids'] as List<dynamic>).cast(),
  rewriteQuizIds: (json['rewrite_quiz_ids'] as List<dynamic>).cast(),
);

CoursePlan _planFromJson(Map<String, dynamic> json, {required int skipped}) =>
    CoursePlan(
      title: json['title'] as String,
      description: json['description'] as String,
      isArabic: json['language'] == 'ar',
      skipped: skipped,
      quizQuestions: json['quiz_questions'] as int,
      quizWishes: json['quiz_wishes'] as String,
      minutes: json['minutes'] as int?,
      isTimeFixed: json['is_time_fixed'] as bool,
      sections: [
        for (final section
            in (json['sections'] as List<dynamic>).cast<Map<String, dynamic>>())
          PlanSection(
            title: section['title'] as String,
            lessons: [
              for (final lesson
                  in (section['lessons'] as List<dynamic>)
                      .cast<Map<String, dynamic>>())
                PlanLesson(
                  title: lesson['title'] as String,
                  videoId: lesson['video_id'] as String,
                  youtubeTitle: lesson['youtube_title'] as String,
                ),
            ],
          ),
      ],
    );

/// The questions for one video. The ID is null for a pasted text.
typedef DraftedQuiz = ({String? videoId, List<QuestionDraft> questions});

@visibleForTesting
List<DraftedQuiz> draftedQuizzesFromJson(Map<String, dynamic> json) => [
  for (final quiz
      in (json['quizzes'] as List<dynamic>).cast<Map<String, dynamic>>())
    (
      videoId: quiz['video_id'] as String?,
      questions: [
        for (final question
            in (quiz['questions'] as List<dynamic>)
                .cast<Map<String, dynamic>>())
          QuestionDraft(
            type: QuestionType.fromCode(question['type'] as String),
            prompt: question['prompt'] as String,
            choices: (question['choices'] as List<dynamic>).cast<String>(),
            correct: question['correct'] as int,
          ),
      ],
    ),
];

@visibleForTesting
AppFailure planFailure(FunctionException error) {
  final details = error.details;
  return switch (details is Map ? details['problem'] : null) {
    'no_videos' => const ValidationFailure(ValidationReason.planNoVideos),
    'too_many_videos' => const ValidationFailure(ValidationReason.planTooMany),
    'limit_reached' => const ValidationFailure(ValidationReason.planLimit),
    'not_allowed' => const PermissionFailure(),
    _ when error.status == 401 => const SessionExpiredFailure(),
    // Also when the function is not installed or has no keys yet.
    _ => const ValidationFailure(ValidationReason.planUnavailable),
  };
}
