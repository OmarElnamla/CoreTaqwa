import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../../core/files/course_file.dart';
import '../../../core/files/reading_time.dart';
import '../../courses/data/course_repository.dart' show filesFromRows;
import '../../courses/domain/course_intro.dart';
import '../domain/creator_application.dart';
import '../domain/managed_course.dart';

final creatorRepositoryProvider = Provider<CreatorRepository>(
  (ref) => SupabaseCreatorRepository(),
);

/// Every method throws an [AppFailure] when it fails. Changing a course that is
/// locked or belongs to someone else throws a [PermissionFailure].
abstract interface class CreatorRepository {
  /// The user's own application to make courses. Null when there is none.
  Future<CreatorApplication?> fetchApplication(String userId);

  /// Sends an application, or a new one after a refusal.
  Future<void> apply(ApplicationAnswers answers);

  /// The user's own courses, last changed first.
  Future<List<OwnCourse>> fetchOwn(
    String userId, {
    required int offset,
    required int limit,
  });

  /// Null when it does not exist, or the user is neither its creator nor an
  /// admin.
  Future<ManagedCourse?> fetchCourse(String id);

  /// Returns the ID of the new course.
  Future<String> createCourse(CourseDetails details);
  Future<void> updateCourse(String id, CourseDetails details);
  Future<void> deleteCourse(String id);

  /// Sets the course's group, or removes it when [link] is null.
  Future<void> saveGroup(String courseId, String? link);

  Future<void> addSection(String courseId, String title);
  Future<void> renameSection(String id, String title);
  Future<void> deleteSection(String id);
  Future<void> reorderSections(String courseId, List<String> ids);

  /// Returns the ID of the new lesson or separate quiz.
  Future<String> addLesson(String sectionId, LessonDetails details);
  Future<void> updateLesson(String id, LessonDetails details);
  Future<void> deleteLesson(String id);
  Future<void> reorderLessons(String sectionId, List<String> ids);

  /// Replaces the quiz. An empty list removes it.
  Future<void> saveQuiz(String lessonId, List<QuestionDraft> questions);

  /// Replaces the entrance exam. An empty list removes it.
  Future<void> saveEntranceExam(String courseId, List<QuestionDraft> questions);

  /// Returns what is missing. Empty means the course was submitted.
  /// Adds a book or a recording to a lesson, either from Google Drive or
  /// uploaded before to [path].
  Future<void> addFile(
    String lessonId, {
    required bool isBook,
    required String title,
    bool isAudio = false,
    String? driveId,
    String? path,
  });

  /// Also removes an uploaded file itself.
  Future<void> deleteFile(CourseFile file);

  Future<void> saveIntro(String courseId, CourseIntro intro);

  Future<List<CourseProblem>> submit(String courseId);

  /// Withdraws a submission, or takes a published course back for editing.
  Future<void> returnToDraft(String courseId);

  /// Opens a closed course for some days or until a chosen time, or for good
  /// when both are null.
  Future<void> openAgain(String courseId, {int? days, DateTime? closesAt});

  /// Typed answers in the user's own courses, the oldest first.
  Future<List<AttemptToMark>> fetchToMark({
    required int offset,
    required int limit,
  });

  /// Marks every typed answer of an attempt, by position. It is final.
  Future<void> mark(String attemptId, Map<int, bool> marks);

  /// Only for the creator of the course and admins.
  Future<CourseStats> fetchStats(String courseId);

  /// The hardest first. Only questions that at least 3 learners answered.
  Future<List<HardQuestion>> fetchHardQuestions(String courseId);

  /// Makes a draft from an own course. Returns the ID of the new course.
  Future<String> copyCourse(String courseId);

  /// Learners with an account, the most recently active first.
  Future<List<CourseLearner>> fetchLearners(
    String courseId, {
    required int offset,
    required int limit,
  });
}

class SupabaseCreatorRepository implements CreatorRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<CreatorApplication?> fetchApplication(String userId) =>
      guardSupabase(() async {
        final row = await _client
            .from('creator_applications')
            .select()
            .eq('user_id', userId)
            .maybeSingle();
        return row == null ? null : CreatorApplication.fromRow(row);
      });

  @override
  Future<void> apply(ApplicationAnswers answers) => _call('apply_as_creator', {
    'p_full_name': answers.fullName.trim(),
    'p_subject': answers.subject.trim(),
    'p_motivation': answers.motivation.trim(),
    'p_link': answers.link,
  });

  @override
  Future<List<OwnCourse>> fetchOwn(
    String userId, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('courses')
        .select(
          'id, title, language, status, rejection_reason, opens_at, closes_at',
        )
        .eq('creator_id', userId)
        .order('updated_at', ascending: false)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        OwnCourse(
          id: row['id'] as String,
          title: row['title'] as String,
          isArabic: row['language'] == 'ar',
          status: CourseStatus.fromCode(row['status'] as String),
          rejectionReason: row['rejection_reason'] as String?,
          opensAt: _time(row['opens_at']),
          closesAt: _time(row['closes_at']),
        ),
    ];
  });

  @override
  Future<ManagedCourse?> fetchCourse(String id) => guardSupabase(() async {
    final row = await _client
        .from('courses')
        .select(
          'id, creator_id, title, description, language, status, '
          'rejection_reason, submitted_at, trailer_video_id, open_days, '
          'estimated_minutes, opens_at, chosen_close_at, '
          'closes_at, creator:profiles!courses_creator_id_fkey(nickname), '
          'certificate_designs(is_current), group:course_groups(link), '
          'entrance:entrance_questions(type, prompt, position, '
          'answer_choices:entrance_choices(id, label, position), '
          'answer_keys:entrance_answer_keys(choice_id)), '
          'intro:course_intros(color, tagline, audience, outcomes, cover_path), '
          'sections(id, title, position, '
          'lessons(id, title, youtube_video_id, pass_percent, position, '
          'is_book, is_media, single_attempt, unlocks_next, due_at, '
          'read_minutes_from, read_minutes_to, '
          'lesson_files(id, kind, title, drive_id, path, is_audio, created_at), '
          'questions(type, prompt, position, '
          'answer_choices(id, label, position), answer_keys(choice_id))))',
        )
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : managedCourseFromRow(row);
  });

  @override
  Future<String> createCourse(CourseDetails details) => guardSupabase(() async {
    final row = await _client
        .from('courses')
        .insert(_courseValues(details))
        .select('id')
        .single();
    return row['id'] as String;
  });

  @override
  Future<void> updateCourse(String id, CourseDetails details) =>
      _update('courses', id, _courseValues(details));

  @override
  Future<void> deleteCourse(String id) => _delete('courses', id);

  @override
  Future<void> saveGroup(String courseId, String? link) =>
      guardSupabase(() async {
        final groups = _client.from('course_groups');
        _checkChanged(
          link == null
              ? await groups.delete().eq('course_id', courseId).select()
              : await groups.upsert({
                  'course_id': courseId,
                  'link': link,
                }).select(),
        );
      });

  @override
  Future<void> addSection(String courseId, String title) => guardSupabase(
    () => _client.from('sections').insert({
      'course_id': courseId,
      'title': title.trim(),
    }),
  );

  @override
  Future<void> renameSection(String id, String title) =>
      _update('sections', id, {'title': title.trim()});

  @override
  Future<void> deleteSection(String id) => _delete('sections', id);

  @override
  Future<void> reorderSections(String courseId, List<String> ids) =>
      _call('reorder_sections', {'p_course_id': courseId, 'p_ids': ids});

  @override
  Future<String> addLesson(String sectionId, LessonDetails details) =>
      guardSupabase(() async {
        final row = await _client
            .from('lessons')
            .insert({
              'section_id': sectionId,
              'is_book': details.isBook,
              ..._lessonValues(details),
            })
            .select('id')
            .single();
        return row['id'] as String;
      });

  @override
  Future<void> updateLesson(String id, LessonDetails details) =>
      _update('lessons', id, _lessonValues(details));

  @override
  Future<void> deleteLesson(String id) => _delete('lessons', id);

  @override
  Future<void> reorderLessons(String sectionId, List<String> ids) =>
      _call('reorder_lessons', {'p_section_id': sectionId, 'p_ids': ids});

  @override
  Future<void> saveQuiz(String lessonId, List<QuestionDraft> questions) =>
      _call('save_quiz', {
        'p_lesson_id': lessonId,
        'p_quiz': quizToJson(questions),
      });

  @override
  Future<void> saveEntranceExam(
    String courseId,
    List<QuestionDraft> questions,
  ) => _call('save_entrance_exam', {
    'p_course_id': courseId,
    'p_exam': quizToJson(questions),
    'p_pass_percent': ManagedCourse.entrancePassPercent,
  });

  @override
  Future<void> addFile(
    String lessonId, {
    required bool isBook,
    required String title,
    bool isAudio = false,
    String? driveId,
    String? path,
  }) => guardSupabase(
    () => _client.from('lesson_files').insert({
      'lesson_id': lessonId,
      'kind': isBook ? 'book' : 'recording',
      'title': title.trim(),
      'drive_id': driveId,
      'path': path,
      'is_audio': isAudio,
    }),
  );

  @override
  Future<void> deleteFile(CourseFile file) async {
    await _delete('lesson_files', file.id);
    final path = file.path;
    if (path == null) return;
    try {
      await guardSupabase(
        () => _client.storage.from('course-files').remove([path]),
      );
    } on AppFailure {
      // Nobody can open it any more. The daily clean-up removes it.
    }
  }

  @override
  Future<void> saveIntro(String courseId, CourseIntro intro) =>
      guardSupabase(() async {
        final intros = _client.from('course_intros');
        final values = {
          'color': intro.color.code,
          'tagline': intro.tagline.trim(),
          'audience': intro.audience.trim(),
          'outcomes': intro.outcomes,
          'cover_path': intro.coverPath,
        };
        // Not an upsert, because the course of an intro can never change.
        final changed = await intros
            .update(values)
            .eq('course_id', courseId)
            .select('course_id');
        if (changed.isEmpty) {
          await intros.insert({'course_id': courseId, ...values});
        }
      });

  @override
  Future<List<CourseProblem>> submit(String courseId) =>
      guardSupabase(() async {
        final problems = await _client.rpc<List<dynamic>>(
          'submit_course',
          params: {'p_course_id': courseId},
        );
        return [
          for (final code in problems) CourseProblem.fromCode(code as String),
        ];
      });

  @override
  Future<void> returnToDraft(String courseId) =>
      _call('return_course_to_draft', {'p_course_id': courseId});

  @override
  Future<void> openAgain(String courseId, {int? days, DateTime? closesAt}) =>
      _call('reopen_course', {
        'p_course_id': courseId,
        'p_days': days,
        'p_closes_at': _timeValue(closesAt),
      });

  @override
  Future<CourseStats> fetchStats(String courseId) => guardSupabase(() async {
    final row = await _client
        .rpc<dynamic>('get_course_stats', params: {'p_course_id': courseId})
        .single();
    return CourseStats(
      learners: row['learners'] as int,
      guests: row['guests'] as int,
      startedThisWeek: row['started_this_week'] as int,
      finished: row['finished'] as int,
      certificates: row['certificates'] as int,
      entered: row['entered'] as int,
    );
  });

  @override
  Future<List<HardQuestion>> fetchHardQuestions(String courseId) =>
      guardSupabase(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_hardest_questions',
          params: {'p_course_id': courseId},
        );
        return [
          for (final row in rows.cast<Map<String, dynamic>>())
            (
              prompt: row['prompt'] as String,
              lessonTitle: row['lesson_title'] as String,
              learnerCount: row['learner_count'] as int,
              wrongPercent: row['wrong_percent'] as int,
            ),
        ];
      });

  @override
  Future<String> copyCourse(String courseId) => guardSupabase(
    () => _client.rpc<String>('copy_course', params: {'p_course_id': courseId}),
  );

  @override
  Future<List<CourseLearner>> fetchLearners(
    String courseId, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_course_learners',
      params: {'p_course_id': courseId, 'p_offset': offset, 'p_limit': limit},
    );
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        CourseLearner(
          nickname: row['nickname'] as String,
          completedCount: row['completed_count'] as int,
          lessonCount: row['lesson_count'] as int,
          lastActiveAt: DateTime.parse(row['last_active_at'] as String),
          hasCertificate: row['has_certificate'] as bool,
          lateCount: row['late_count'] as int,
        ),
    ];
  });

  @override
  Future<List<AttemptToMark>> fetchToMark({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_attempts_to_mark',
      params: {'p_offset': offset, 'p_limit': limit},
    );
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        AttemptToMark(
          id: row['attempt_id'] as String,
          courseTitle: row['course_title'] as String,
          lessonTitle: row['lesson_title'] as String,
          isArabic: row['language'] == 'ar',
          answers: [
            for (final answer in _ordered(row['answers']))
              TypedAnswer(
                position: answer['position'] as int,
                prompt: answer['prompt'] as String,
                text: answer['answer'] as String,
              ),
          ],
        ),
    ];
  });

  @override
  Future<void> mark(String attemptId, Map<int, bool> marks) => guardSupabase(
    () async {
      try {
        await _client.rpc<void>(
          'mark_attempt',
          params: {
            'p_attempt_id': attemptId,
            'p_marks': {
              for (final MapEntry(:key, :value) in marks.entries) '$key': value,
            },
          },
        );
      } on PostgrestException catch (error) {
        // Marked on another phone. The list only has to be loaded again.
        if (error.code != 'CT001') rethrow;
      }
    },
  );

  Map<String, dynamic> _courseValues(CourseDetails details) => {
    'title': details.title.trim(),
    'description': details.description.trim(),
    'language': details.isArabic ? 'ar' : 'en',
    'trailer_video_id': details.trailerVideoId,
    'opens_at': _timeValue(details.opensAt),
    'open_days': details.openDays,
    'chosen_close_at': _timeValue(details.closesAt),
    'estimated_minutes': details.minutes,
  };

  Map<String, dynamic> _lessonValues(LessonDetails details) => {
    'title': details.title.trim(),
    'youtube_video_id': details.videoId,
    'is_media': details.isMedia,
    'pass_percent': details.passPercent,
    'single_attempt': details.isSingleAttempt,
    'unlocks_next': details.unlocksNext,
    'due_at': _timeValue(details.dueAt),
    'read_minutes_from': details.readingTime?.from,
    'read_minutes_to': details.readingTime?.to,
  };

  Future<void> _call(String function, Map<String, dynamic> params) =>
      guardSupabase(() => _client.rpc<void>(function, params: params));

  Future<void> _update(String table, String id, Map<String, dynamic> values) =>
      guardSupabase(() async {
        _checkChanged(
          await _client.from(table).update(values).eq('id', id).select('id'),
        );
      });

  Future<void> _delete(String table, String id) => guardSupabase(() async {
    _checkChanged(await _client.from(table).delete().eq('id', id).select('id'));
  });

  /// RLS does not raise an error: it simply changes no rows.
  void _checkChanged(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) throw const PermissionFailure();
  }
}

@visibleForTesting
ManagedCourse managedCourseFromRow(Map<String, dynamic> row) => ManagedCourse(
  id: row['id'] as String,
  creatorId: row['creator_id'] as String,
  creatorNickname:
      (row['creator'] as Map<String, dynamic>?)?['nickname'] as String? ?? '',
  details: CourseDetails(
    title: row['title'] as String,
    description: row['description'] as String,
    isArabic: row['language'] == 'ar',
    trailerVideoId: row['trailer_video_id'] as String?,
    opensAt: _time(row['opens_at']),
    openDays: row['open_days'] as int?,
    closesAt: _time(row['chosen_close_at']),
    minutes: row['estimated_minutes'] as int?,
  ),
  status: CourseStatus.fromCode(row['status'] as String),
  rejectionReason: row['rejection_reason'] as String?,
  submittedAt: row['submitted_at'] as String?,
  closesAt: _time(row['closes_at']),
  // Old designs stay as long as someone has a certificate with them.
  hasCertificate: (row['certificate_designs'] as List<dynamic>? ?? const [])
      .any((design) => (design as Map<String, dynamic>)['is_current'] == true),
  groupLink: (row['group'] as Map<String, dynamic>?)?['link'] as String?,
  entranceExam: [
    for (final question in _ordered(row['entrance'] ?? const <dynamic>[]))
      _question(question),
  ],
  intro: switch (row['intro']) {
    final Map<String, dynamic> intro => CourseIntro.fromRow(intro),
    _ => null,
  },
  sections: [
    for (final section in _ordered(row['sections']))
      ManagedSection(
        id: section['id'] as String,
        title: section['title'] as String,
        lessons: [
          for (final lesson in _ordered(section['lessons']))
            ManagedLesson(
              id: lesson['id'] as String,
              details: LessonDetails(
                title: lesson['title'] as String,
                videoId: lesson['youtube_video_id'] as String?,
                passPercent: lesson['pass_percent'] as int,
                isBook: lesson['is_book'] as bool? ?? false,
                isMedia: lesson['is_media'] as bool? ?? false,
                isSingleAttempt: lesson['single_attempt'] as bool? ?? false,
                unlocksNext: lesson['unlocks_next'] as bool? ?? false,
                dueAt: _time(lesson['due_at']),
                readingTime: readingTimeFrom(lesson),
              ),
              files: filesFromRows(lesson['lesson_files']),
              quiz: [
                for (final question in _ordered(lesson['questions']))
                  _question(question),
              ],
            ),
        ],
      ),
  ],
);

/// With its time zone, which the server needs.
String? _timeValue(DateTime? time) => time?.toUtc().toIso8601String();

DateTime? _time(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

QuestionDraft _question(Map<String, dynamic> row) {
  final choices = _ordered(row['answer_choices']);
  final key = row['answer_keys'] as Map<String, dynamic>?;
  final correct = choices.indexWhere(
    (choice) => choice['id'] == key?['choice_id'],
  );
  return QuestionDraft(
    type: QuestionType.fromCode(row['type'] as String),
    prompt: row['prompt'] as String,
    choices: [for (final choice in choices) choice['label'] as String],
    correct: correct < 0 ? null : correct,
  );
}

List<Map<String, dynamic>> _ordered(Object? rows) =>
    (rows! as List<dynamic>).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));

/// Questions as the server takes them.
List<Map<String, Object?>> quizToJson(List<QuestionDraft> questions) => [
  for (final question in questions)
    {
      'type': question.type.code,
      'prompt': question.prompt.trim(),
      if (question.type == QuestionType.multipleChoice)
        'choices': [for (final choice in question.choices) choice.trim()],
      if (question.type != QuestionType.typed) 'correct': question.correct,
    },
];
