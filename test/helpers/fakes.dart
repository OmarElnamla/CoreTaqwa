import 'dart:async';

import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/data/course_repository.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/lessons/data/progress_repository.dart';
import 'package:coretaqwa/features/lessons/domain/watch_tracker.dart';
import 'package:coretaqwa/features/lessons/presentation/lesson_player.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';
import 'package:coretaqwa/features/quizzes/data/quiz_repository.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:flutter/widgets.dart';

class FakeSettingsStore implements SettingsStore {
  FakeSettingsStore([Map<SettingKey, String>? values]) : values = {...?values};

  final Map<SettingKey, String> values;

  @override
  String? read(SettingKey key) => values[key];

  @override
  Future<void> write(SettingKey key, String value) async => values[key] = value;
}

/// Behaves like the server: accepts [validCode] and one existing account.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository([this._status = const NoSession()]);

  static const validCode = '123456';
  static const existingEmail = 'member@example.com';
  static const existingPassword = 'Passw0rdOne';

  AuthStatus _status;
  AppFailure? nextFailure;
  final calls = <String>[];
  final _changes = StreamController<AuthStatus>.broadcast();
  String _pendingEmail = '';

  void emit(AuthStatus status) {
    _status = status;
    _changes.add(status);
  }

  void _call(String name) {
    calls.add(name);
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  AuthStatus get currentStatus => _status;

  @override
  Stream<AuthStatus> get statusChanges => _changes.stream;

  @override
  Future<void> initialize() async => _call('initialize');

  @override
  Future<void> startGuest() async {
    _call('startGuest');
    emit(const Guest('guest-id'));
  }

  @override
  Future<void> sendSignUpCode(String email) async {
    _call('sendSignUpCode');
    if (email == existingEmail) {
      throw const ValidationFailure(ValidationReason.emailTaken);
    }
    _pendingEmail = email;
  }

  @override
  Future<void> verifySignUpCode({
    required String email,
    required String code,
  }) async {
    _call('verifySignUpCode');
    _checkCode(code);
    emit(PasswordPending(_status.userId!, isReset: false));
  }

  @override
  Future<void> sendResetCode(String email) async {
    _call('sendResetCode');
    _pendingEmail = email;
  }

  @override
  Future<void> verifyResetCode({
    required String email,
    required String code,
  }) async {
    _call('verifyResetCode');
    _checkCode(code);
    emit(const PasswordPending('member-id', isReset: true));
  }

  @override
  Future<void> setPassword(String password) async {
    _call('setPassword');
    emit(Registered(_status.userId!, email: _pendingEmail));
  }

  @override
  Future<void> logIn({required String email, required String password}) async {
    _call('logIn');
    if (email != existingEmail || password != existingPassword) {
      throw const ValidationFailure(ValidationReason.wrongCredentials);
    }
    emit(Registered('member-id', email: email));
  }

  @override
  Future<void> logOut() async {
    _call('logOut');
    emit(const NoSession());
  }

  void _checkCode(String code) {
    if (code != validCode) {
      throw const ValidationFailure(ValidationReason.invalidCode);
    }
  }
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository([Map<String, String>? nicknames])
    : nicknames = {...?nicknames};

  final Map<String, String> nicknames;
  AppFailure? nextFailure;

  @override
  Future<String?> fetchNickname(String userId) async {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
    return nicknames[userId];
  }

  @override
  Future<void> saveNickname(String userId, String nickname) async {
    final taken = nicknames.entries.any(
      (entry) => entry.key != userId && entry.value == nickname,
    );
    if (taken) throw const ValidationFailure(ValidationReason.nicknameTaken);
    nicknames[userId] = nickname;
  }
}

class FakeCourseRepository implements CourseRepository {
  FakeCourseRepository(this._progress);

  final FakeProgressRepository _progress;
  final courses = <Course>[];

  /// Courses that were taken offline.
  final unavailable = <String>{};
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  String? _cover(Course course) => course.lessons.firstOrNull?.videoId;

  @override
  Future<List<CourseSummary>> fetchPublished({
    required int offset,
    required int limit,
  }) async {
    _maybeFail();
    return [
      for (final course
          in courses
              .where((course) => !unavailable.contains(course.id))
              .skip(offset)
              .take(limit))
        CourseSummary(
          id: course.id,
          title: course.title,
          isArabic: course.isArabic,
          creatorNickname: course.creatorNickname,
          lessonCount: course.lessons.length,
          coverVideoId: _cover(course),
        ),
    ];
  }

  @override
  Future<Course?> fetchCourse(String id) async {
    _maybeFail();
    if (unavailable.contains(id)) return null;
    return courses
        .where((course) => course.id == id)
        .firstOrNull
        ?.withProgress(_progress.saved);
  }

  @override
  Future<List<StartedCourse>> fetchStarted() async {
    _maybeFail();
    return [
      for (final course in courses.map((c) => c.withProgress(_progress.saved)))
        if (course.isStarted)
          StartedCourse(
            id: course.id,
            title: unavailable.contains(course.id) ? null : course.title,
            isArabic: course.isArabic,
            coverVideoId: unavailable.contains(course.id)
                ? null
                : _cover(course),
            lessonCount: course.lessons.length,
            completedCount: course.lessons
                .where((lesson) => lesson.progress.isCompleted)
                .length,
          ),
    ];
  }
}

/// Adds up played seconds like the server does.
class FakeProgressRepository implements ProgressRepository {
  final saved = <String, LessonProgress>{};
  final calls = <List<PlayedRange>>[];
  final _watched = <String, List<PlayedRange>>{};

  /// Lessons with a quiz that is not passed yet.
  final openQuizzes = <String>{};

  /// Errors for the next calls, in order.
  final failures = <AppFailure>[];
  bool acceptNext = true;

  @override
  Future<({LessonProgress progress, bool accepted})> save({
    required String lessonId,
    required List<PlayedRange> ranges,
    required int durationSeconds,
  }) async {
    calls.add(ranges);
    if (failures.isNotEmpty) throw failures.removeAt(0);
    if (!acceptNext) {
      acceptNext = true;
      return (
        progress: saved[lessonId] ?? const LessonProgress(isStarted: true),
        accepted: false,
      );
    }
    final watched = mergeRanges([...?_watched[lessonId], ...ranges]);
    _watched[lessonId] = watched;
    final seconds = watched.fold(0, (sum, r) => sum + r.end - r.start);
    final before = saved[lessonId] ?? const LessonProgress();
    final isWatched = before.isWatched || seconds * 10 >= durationSeconds * 9;
    final progress = LessonProgress(
      watchedSeconds: seconds,
      isStarted: true,
      isWatched: isWatched,
      isCompleted:
          before.isCompleted || (isWatched && !openQuizzes.contains(lessonId)),
    );
    saved[lessonId] = progress;
    return (progress: progress, accepted: true);
  }
}

/// Grades like the server does.
class FakeQuizRepository implements QuizRepository {
  FakeQuizRepository(this._progress);

  final FakeProgressRepository _progress;
  final _quizzes = <String, Quiz>{};
  final _keys = <String, Map<String, String>>{};
  final submitted = <Map<String, String>>[];
  AppFailure? nextFailure;

  /// When set, the next submit waits for it.
  Completer<void>? gate;

  /// [key] maps each question ID to its correct choice ID.
  void add(String lessonId, Quiz quiz, Map<String, String> key) {
    _quizzes[lessonId] = quiz;
    _keys[lessonId] = key;
    _progress.openQuizzes.add(lessonId);
  }

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<Quiz?> fetchQuiz(String lessonId) async {
    _maybeFail();
    final quiz = _quizzes[lessonId];
    return _progress.openQuizzes.contains(lessonId) ? quiz : quiz?.passed();
  }

  @override
  Future<QuizResult> submit({
    required String lessonId,
    required Map<String, String> answers,
  }) async {
    await gate?.future;
    _maybeFail();
    submitted.add(answers);
    final key = _keys[lessonId]!;
    final isRight = {
      for (final MapEntry(key: question, value: choice) in key.entries)
        question: answers[question] == choice,
    };
    final right = isRight.values.where((value) => value).length;
    final score = right * 100 ~/ key.length;
    final isPassed = score >= _quizzes[lessonId]!.passPercent;
    if (isPassed) _progress.openQuizzes.remove(lessonId);
    final before = _progress.saved[lessonId] ?? const LessonProgress();
    final after = before.updated(
      isCompleted:
          before.isWatched && !_progress.openQuizzes.contains(lessonId),
    );
    _progress.saved[lessonId] = after;
    return QuizResult(
      scorePercent: score,
      isPassed: isPassed,
      isLessonCompleted: after.isCompleted,
      isRight: isRight,
    );
  }
}

/// Stands in for the YouTube player and lets a test press its buttons.
class FakePlayer {
  FakePlayer({this.duration = 20});

  final double duration;
  late String videoId;
  late ValueChanged<PlayerReading> _onReading;
  late ValueChanged<PlayerProblem> _onProblem;

  Widget build({
    required String videoId,
    required ValueChanged<PlayerReading> onReading,
    required ValueChanged<PlayerProblem> onProblem,
    Key? key,
  }) {
    this.videoId = videoId;
    _onReading = onReading;
    _onProblem = onProblem;
    return SizedBox(key: key);
  }

  /// Plays from one second to another, then pauses.
  void play(double from, double to) {
    for (var position = from; position < to; position += 0.4) {
      _report(position, isPlaying: true);
    }
    _report(to, isPlaying: true);
    _report(to, isPlaying: false);
  }

  void fail(PlayerProblem problem) => _onProblem(problem);

  void _report(double position, {required bool isPlaying}) => _onReading(
    PlayerReading(position: position, duration: duration, isPlaying: isPlaying),
  );
}

/// Two courses, one per language. The app language does not matter to them.
List<Course> sampleCourses() => const [
  Course(
    id: 'arabic',
    title: 'أساسيات البرمجة',
    description: 'دورة للمبتدئين.',
    isArabic: true,
    creatorNickname: 'badr',
    sections: [
      Section(
        title: 'البداية',
        lessons: [Lesson(id: 'a1', title: 'المتغيرات', videoId: 'video-a1')],
      ),
    ],
  ),
  Course(
    id: 'english',
    title: 'Flutter basics',
    description: 'A course for beginners.',
    isArabic: false,
    creatorNickname: 'amal',
    sections: [
      Section(
        title: 'First steps',
        lessons: [
          Lesson(id: 'e1', title: 'Widgets', videoId: 'video-e1'),
          Lesson(id: 'e2', title: 'Layouts', videoId: 'video-e2'),
        ],
      ),
      Section(
        title: 'Going further',
        lessons: [Lesson(id: 'e3', title: 'State', videoId: 'video-e3')],
      ),
    ],
  ),
];

/// Two questions: a multiple choice one and a true/false one.
Quiz sampleQuiz({required bool isArabic}) => Quiz(
  passPercent: 70,
  isPassed: false,
  questions: [
    Question(
      id: 'q1',
      prompt: isArabic ? 'ما المتغير؟' : 'What is a widget?',
      choices: [
        AnswerChoice(id: 'q1-wrong', label: isArabic ? 'لون' : 'A color'),
        AnswerChoice(
          id: 'q1-right',
          label: isArabic ? 'اسم لقيمة' : 'A part of the screen',
        ),
      ],
    ),
    Question(
      id: 'q2',
      prompt: isArabic ? 'يمكن تغيير قيمته.' : 'Widgets can be nested.',
      choices: [
        AnswerChoice(id: 'q2-right', label: isArabic ? 'صحيح' : 'True'),
        AnswerChoice(id: 'q2-wrong', label: isArabic ? 'خطأ' : 'False'),
      ],
    ),
  ],
);

const sampleQuizKey = {'q1': 'q1-right', 'q2': 'q2-right'};
