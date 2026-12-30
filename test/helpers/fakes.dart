import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:coretaqwa/core/certificates/certificate_design.dart';
import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/files/course_file.dart';
import 'package:coretaqwa/core/reminders/reminder_scheduler.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/core/video/lesson_player.dart';
import 'package:coretaqwa/core/widgets/account_badge.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/certificates/data/certificate_repository.dart';
import 'package:coretaqwa/features/certificates/domain/certificate.dart';
import 'package:coretaqwa/features/courses/data/course_file_repository.dart';
import 'package:coretaqwa/features/courses/data/course_repository.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/courses/domain/course_intro.dart';
import 'package:coretaqwa/features/creator/data/course_plan_repository.dart';
import 'package:coretaqwa/features/creator/data/creator_repository.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/features/creator/domain/creator_application.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/feedback/data/feedback_repository.dart';
import 'package:coretaqwa/features/feedback/domain/feedback.dart';
import 'package:coretaqwa/features/help/data/help_repository.dart';
import 'package:coretaqwa/features/lessons/data/progress_repository.dart';
import 'package:coretaqwa/features/lessons/domain/watch_tracker.dart';
import 'package:coretaqwa/features/moderation/data/moderation_repository.dart';
import 'package:coretaqwa/features/moderation/domain/moderation.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';
import 'package:coretaqwa/features/profile/domain/creator_card.dart';
import 'package:coretaqwa/features/profile/domain/profile.dart';
import 'package:coretaqwa/features/quizzes/data/quiz_repository.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:coretaqwa/features/reviews/data/review_repository.dart';
import 'package:coretaqwa/features/reviews/domain/review.dart';
import 'package:coretaqwa/features/study/data/study_repository.dart';
import 'package:coretaqwa/features/study/domain/study.dart';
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

  /// The Google account chosen next. Null closes Google's dialog.
  String? googleEmail;

  @override
  var hasGoogle = false;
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

  @override
  Future<void> continueWithGoogle({bool leaveGuest = false}) async {
    _call(leaveGuest ? 'leaveGuestForGoogle' : 'continueWithGoogle');
    final email = googleEmail;
    if (email == null) return;
    final guestId = _status is Guest ? _status.userId : null;
    if (email == existingEmail) {
      if (guestId != null && !leaveGuest) {
        throw const ValidationFailure(ValidationReason.googleAccountTaken);
      }
      return emit(Registered('member-id', email: email));
    }
    emit(Registered(guestId ?? 'google-id', email: email, hasPassword: false));
  }

  @override
  Future<bool> deleteAccount({String? password}) async {
    _call('deleteAccount');
    if (_status case Registered(hasPassword: true)
        when password != existingPassword) {
      throw const ValidationFailure(ValidationReason.wrongCredentials);
    }
    if (_status case Registered(hasPassword: false, :final email)) {
      if (googleEmail == null) return false;
      if (googleEmail != email) {
        throw const ValidationFailure(ValidationReason.googleAccountWrong);
      }
    }
    emit(const NoSession());
    return true;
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

  /// Everything besides the nickname, by user ID.
  final details = <String, OwnProfile>{};

  /// The emails of the users, by ID.
  final emails = <String, String>{};
  final reported = <String>[];
  AppFailure? nextPageFailure;

  OwnProfile _profile(String userId) => OwnProfile(
    nickname: nicknames[userId],
    bio: details[userId]?.bio ?? '',
    link: details[userId]?.link,
    showsEmail: details[userId]?.showsEmail ?? false,
  );

  @override
  Future<OwnProfile> fetchOwnProfile(String userId) async => _profile(userId);

  @override
  Future<void> saveProfile(String userId, OwnProfile profile) async {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
    await saveNickname(userId, profile.nickname!);
    details[userId] = profile;
  }

  @override
  Future<PublicProfile?> fetchProfile(String userId) async {
    if (nextPageFailure case final failure?) {
      nextPageFailure = null;
      throw failure;
    }
    final profile = _profile(userId);
    if (profile.nickname == null) return null;
    return PublicProfile(
      nickname: profile.nickname!,
      bio: profile.bio,
      link: profile.link,
      email: profile.showsEmail ? emails[userId] : null,
      picture: cards[userId]?.picture,
      learnerCount: cards[userId]?.learnerCount ?? 0,
      isCreator: cards[userId] != null,
      badge: cards[userId]?.badge,
    );
  }

  @override
  Future<void> reportProfile(String userId) async => reported.add(userId);

  /// By user ID. The own picture belongs to [ownId].
  final cards = <String, CreatorCard>{};
  String ownId = 'member-id';

  @override
  Future<CreatorCard?> fetchCreatorCard(String userId) async =>
      cards[userId] ?? const CreatorCard();

  void setPicture(String userId, Uint8List? picture) =>
      cards[userId] = CreatorCard(
        picture: picture,
        learnerCount: cards[userId]?.learnerCount ?? 0,
        badge: cards[userId]?.badge,
      );

  @override
  Future<void> savePicture(Uint8List png) async {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
    setPicture(ownId, png);
  }

  @override
  Future<void> removePicture(String userId) async => setPicture(userId, null);
}

class FakeCourseRepository implements CourseRepository {
  FakeCourseRepository(this._progress);

  final FakeProgressRepository _progress;
  final courses = <Course>[];

  /// By user ID.
  final badges = <String, AccountBadge>{};

  /// Courses that were taken offline.
  final unavailable = <String>{};

  /// Creators the user blocked.
  final blocked = <String>{};
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  /// Limited courses whose time is over.
  final closed = <String>{};

  /// Makes only My Learning fail, until it is set back to null.
  AppFailure? startedFailure;

  /// Ids of the courses in the Trending row, in order.
  final trending = <String>[];

  /// Makes only the Trending row fail, until it is set back to null.
  AppFailure? trendingFailure;

  @override
  Future<List<CourseSummary>> fetchTrending() async {
    if (trendingFailure case final failure?) throw failure;
    final picked = [
      for (final id in trending)
        ...courses.where(
          (c) =>
              c.id == id &&
              !closed.contains(id) &&
              !unavailable.contains(id) &&
              !blocked.contains(c.creatorId),
        ),
    ].take(5).toList();
    if (picked.length < 2) return const [];
    return [for (final course in picked) _summaryOf(course)];
  }

  @override
  Future<List<CourseSummary>> fetchCoursesOf(String nickname) async => [
    for (final course in courses)
      if (course.creatorNickname == nickname &&
          !unavailable.contains(course.id))
        _summaryOf(course),
  ];

  /// Every search and language choice that was asked for.
  final filters = <CourseFilter>[];

  String? _cover(Course course) =>
      course.trailerVideoId ??
      course.lessons.where((lesson) => !lesson.isQuiz).firstOrNull?.videoId;

  @override
  Future<List<CourseSummary>> fetchPublished(
    CourseFilter filter, {
    required int offset,
    required int limit,
  }) async {
    filters.add(filter);
    _maybeFail();
    return [
      for (final course
          in courses
              .where((course) => !unavailable.contains(course.id))
              .where((course) => !closed.contains(course.id))
              .where((course) => course.title.contains(filter.query))
              .where(
                (course) =>
                    filter.isArabic == null ||
                    filter.isArabic == course.isArabic,
              )
              .where(
                (course) =>
                    filter.length == null ||
                    (course.minutes != null &&
                        filter.length!.fits(course.minutes!)),
              )
              .where((course) => !blocked.contains(course.creatorId))
              .skip(offset)
              .take(limit))
        _summaryOf(course),
    ];
  }

  CourseSummary _summaryOf(Course course) => CourseSummary(
    id: course.id,
    title: course.title,
    isArabic: course.isArabic,
    creatorNickname: course.creatorNickname,
    creatorBadge: badges[course.creatorId],
    lessonCount: course.lessons.where((l) => !l.isQuiz).length,
    quizCount: course.lessons.where((l) => l.isQuiz).length,
    coverVideoId: _cover(course),
    opensAt: course.opensAt,
    closesAt: course.closesAt,
    minutes: course.minutes,
  );

  @override
  Future<Course?> fetchCourse(String id) async {
    _maybeFail();
    if (unavailable.contains(id) || closed.contains(id)) return null;
    final course = courses
        .where((course) => course.id == id)
        .firstOrNull
        ?.withProgress(_progress.saved);
    if (course == null) return null;
    if (!course.hasEntranceExam) return _untilGate(course);
    final isIn = entered.contains(id);
    // As the server: no lessons before the entrance exam is passed.
    return Course(
      id: course.id,
      title: course.title,
      description: course.description,
      isArabic: course.isArabic,
      creatorId: course.creatorId,
      creatorNickname: course.creatorNickname,
      hasEntranceExam: true,
      hasEntered: isIn,
      sections: [
        for (final section in course.sections)
          Section(
            title: section.title,
            lessons: isIn ? section.lessons : const [],
          ),
      ],
    );
  }

  /// Lessons whose quiz must be passed before anything after them appears.
  final gates = <String>{};

  Course _untilGate(Course course) {
    final all = course.lessons;
    final gate = all.indexWhere(
      (lesson) =>
          gates.contains(lesson.id) &&
          _progress.openQuizzes.contains(lesson.id),
    );
    if (gate < 0) return course;
    final seen = {for (final lesson in all.take(gate + 1)) lesson.id};
    return Course(
      id: course.id,
      title: course.title,
      description: course.description,
      isArabic: course.isArabic,
      creatorId: course.creatorId,
      creatorNickname: course.creatorNickname,
      hiddenCount: all.length - gate - 1,
      sections: [
        for (final section in course.sections)
          if (section.lessons.any((lesson) => seen.contains(lesson.id)))
            Section(
              title: section.title,
              lessons: [
                for (final lesson in section.lessons)
                  if (seen.contains(lesson.id)) lesson,
              ],
            ),
      ],
    );
  }

  /// Courses whose entrance exam the user passed.
  final entered = <String>{};

  @override
  Future<List<StartedCourse>> fetchStarted() async {
    _maybeFail();
    if (startedFailure case final failure?) throw failure;
    return [
      for (final course in courses.map((c) => c.withProgress(_progress.saved)))
        if (course.isStarted)
          StartedCourse(
            id: course.id,
            title: unavailable.contains(course.id) ? null : course.title,
            isArabic: course.isArabic,
            opensAt: course.opensAt,
            closesAt: course.closesAt,
            isClosed: closed.contains(course.id),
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

  /// Pages that were read, by lesson.
  final pages = <String, Set<int>>{};

  @override
  Future<LessonProgress> saveBook({
    required String lessonId,
    required Set<int> pages,
    required int lastPage,
    required int pageCount,
  }) async {
    if (failures.isNotEmpty) throw failures.removeAt(0);
    final read = this.pages.putIfAbsent(lessonId, () => {})..addAll(pages);
    final isWatched = read.length * 10 >= pageCount * 9;
    return saved[lessonId] = LessonProgress(
      isStarted: true,
      isWatched: isWatched,
      isCompleted: isWatched && !openQuizzes.contains(lessonId),
      pagesRead: read.length,
      pageCount: pageCount,
      lastPage: lastPage,
    );
  }
}

/// Books and other files, without a server or a real PDF.
class FakeCourseFileRepository implements CourseFileRepository {
  /// Names of the uploaded files, by their place.
  final uploaded = <String, String>{};
  AppFailure? nextFailure;

  /// Thrown for every book until it is set back to null.
  AppFailure? bookFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<String> upload(String courseId, ChosenFile file) async {
    _maybeFail();
    final path = '$courseId/file-${uploaded.length}.${file.ending}';
    uploaded[path] = file.name;
    return path;
  }

  @override
  Future<String> uploadCover(String courseId, Uint8List png) async {
    _maybeFail();
    final path = '$courseId/file-${uploaded.length}.png';
    uploaded[path] = 'cover';
    return path;
  }

  @override
  Future<Uri> downloadAddress(CourseFile file) async {
    _maybeFail();
    return file.drivePage ?? Uri.parse('https://files.example/${file.path}');
  }

  @override
  Future<Uri> playAddress(CourseFile file) async =>
      Uri.parse('https://files.example/${file.path}');

  @override
  Future<String> openBook(
    CourseFile file, {
    void Function(double? share)? onProgress,
  }) async {
    if (bookFailure case final failure?) throw failure;
    return 'book.pdf';
  }

  @override
  Future<Uint8List> fetchCover(String path) async => _pixel;
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Stands in for the PDF viewer.
class FakeBook {
  FakeBook({this.pageCount = 10});

  final int pageCount;
  late int firstPage;
  late void Function(int page, int pageCount) _onPage;

  Widget build({
    required String path,
    required int firstPage,
    required void Function(int page, int pageCount) onPage,
  }) {
    this.firstPage = firstPage;
    _onPage = onPage;
    return const SizedBox.expand();
  }

  void turnTo(int page) => _onPage(page, pageCount);
}

/// Grades like the server does.
class FakeQuizRepository implements QuizRepository {
  FakeQuizRepository(this._progress);

  final FakeProgressRepository _progress;
  final _quizzes = <String, Quiz>{};
  final _keys = <String, Map<String, String>>{};
  final submitted = <Map<String, String>>[];
  AppFailure? nextFailure;

  /// Quizzes without a video.
  final separate = <String>{};

  /// When set, the next submit waits for it.
  Completer<void>? gate;

  /// Called when an entrance exam is passed, with the course ID.
  void Function(String courseId)? onEntrancePassed;

  /// Replaces a quiz, for example when its attempt was marked.
  void replace(String lessonId, Quiz quiz) => _quizzes[lessonId] = quiz;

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
    if (_quizzes[lessonId]!.questions.any((question) => question.isTyped)) {
      return const QuizResult(
        isWaiting: true,
        scorePercent: 0,
        isPassed: false,
        isLessonCompleted: false,
        isRight: {},
      );
    }
    final key = _keys[lessonId]!;
    final isRight = {
      for (final MapEntry(key: question, value: choice) in key.entries)
        question: answers[question] == choice,
    };
    final right = isRight.values.where((value) => value).length;
    final score = right * 100 ~/ key.length;
    final isPassed = score >= _quizzes[lessonId]!.passPercent;
    if (entranceCourseId(lessonId) case final courseId?) {
      if (isPassed) onEntrancePassed?.call(courseId);
      return QuizResult(
        scorePercent: score,
        isPassed: isPassed,
        isLessonCompleted: false,
        isRight: const {},
      );
    }
    if (isPassed) _progress.openQuizzes.remove(lessonId);
    final before = _progress.saved[lessonId] ?? const LessonProgress();
    final after = before.updated(
      isCompleted:
          (before.isWatched || separate.contains(lessonId)) &&
          !_progress.openQuizzes.contains(lessonId),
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
    isAudio = null;
    _onReading = onReading;
    _onProblem = onProblem;
    return SizedBox(key: key);
  }

  /// Whether an own sound file is on screen. Null for YouTube.
  bool? isAudio;

  Widget buildMedia({
    required Future<Uri> Function() address,
    required bool isAudio,
    required ValueChanged<PlayerReading> onReading,
    Key? key,
  }) {
    this.isAudio = isAudio;
    _onReading = onReading;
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
    creatorId: 'badr-id',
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
    creatorId: 'amal-id',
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

/// Keeps courses in memory and follows the server's rules about status.
class FakeCreatorRepository implements CreatorRepository {
  final courses = <String, ManagedCourse>{};
  final applications = <String, CreatorApplication>{};

  /// Lets a user make courses without going through the form.
  void approve(String userId) => decide(userId, ApplicationStatus.approved);

  void decide(String userId, ApplicationStatus status, {String? reason}) {
    final old = applications[userId];
    applications[userId] = CreatorApplication(
      userId: userId,
      answers:
          old?.answers ??
          const ApplicationAnswers(
            fullName: 'Badr Example',
            subject: 'Reading the Quran',
            motivation: 'I have taught it for years.',
          ),
      status: status,
      rejectionReason: reason,
      submittedAt: old?.submittedAt ?? _newId('time'),
    );
  }

  /// Typed answers that wait, and the marks they got.
  final toMark = <AttemptToMark>[];
  final marks = <String, Map<int, bool>>{};

  @override
  Future<List<AttemptToMark>> fetchToMark({
    required int offset,
    required int limit,
  }) async => toMark.skip(offset).take(limit).toList();

  /// Numbers and learners by course ID.
  final stats = <String, CourseStats>{};
  final learners = <String, List<CourseLearner>>{};
  final hardQuestions = <String, List<HardQuestion>>{};

  /// The courses that were copied.
  final copied = <String>[];

  @override
  Future<List<HardQuestion>> fetchHardQuestions(String courseId) async {
    if (statsFailure case final failure?) throw failure;
    return hardQuestions[courseId] ?? const [];
  }

  @override
  Future<String> copyCourse(String courseId) async {
    _maybeFail();
    copied.add(courseId);
    return createCourse(
      const CourseDetails(title: 'My course (copy)', isArabic: false),
    );
  }

  /// Makes the numbers and learners fail, until it is set back to null.
  AppFailure? statsFailure;

  @override
  Future<CourseStats> fetchStats(String courseId) async {
    if (statsFailure case final failure?) throw failure;
    return stats[courseId] ??
        const CourseStats(
          learners: 0,
          guests: 0,
          startedThisWeek: 0,
          finished: 0,
          certificates: 0,
          entered: 0,
        );
  }

  @override
  Future<List<CourseLearner>> fetchLearners(
    String courseId, {
    required int offset,
    required int limit,
  }) async {
    if (statsFailure case final failure?) throw failure;
    return (learners[courseId] ?? const []).skip(offset).take(limit).toList();
  }

  @override
  Future<void> mark(String attemptId, Map<int, bool> values) async {
    _maybeFail();
    toMark.removeWhere((attempt) => attempt.id == attemptId);
    marks[attemptId] = {...values};
  }

  @override
  Future<CreatorApplication?> fetchApplication(String userId) async {
    _maybeFail();
    return applications[userId];
  }

  @override
  Future<void> apply(ApplicationAnswers answers) async {
    _maybeFail();
    applications['member-id'] = CreatorApplication(
      userId: 'member-id',
      answers: answers,
      status: ApplicationStatus.pending,
      rejectionReason: null,
      submittedAt: _newId('time'),
    );
  }

  AppFailure? nextFailure;

  /// Only for loading a course, for example after a change was saved.
  AppFailure? nextFetchFailure;
  var _nextId = 0;

  String _newId(String kind) => '$kind-${_nextId++}';

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  void replace(
    String id, {
    CourseDetails? details,
    CourseStatus? status,
    String? rejectionReason,
    List<ManagedSection>? sections,
    DateTime? closesAt,
    bool? hasCertificate,
    ({String? link})? group,
    List<QuestionDraft>? entranceExam,
    CourseIntro? intro,
  }) {
    final old = courses[id]!;
    courses[id] = ManagedCourse(
      id: id,
      creatorId: old.creatorId,
      creatorNickname: old.creatorNickname,
      details: details ?? old.details,
      status: status ?? old.status,
      rejectionReason: rejectionReason,
      submittedAt: status == CourseStatus.pendingReview
          ? _newId('time')
          : old.submittedAt,
      sections: sections ?? old.sections,
      closesAt: closesAt,
      hasCertificate: hasCertificate ?? old.hasCertificate,
      groupLink: group == null ? old.groupLink : group.link,
      entranceExam: entranceExam ?? old.entranceExam,
      intro: intro ?? old.intro,
    );
  }

  void _edit(
    bool Function(ManagedCourse course) isIn,
    List<ManagedSection> Function(ManagedCourse course) change,
  ) {
    _maybeFail();
    final course = courses.values.firstWhere(isIn);
    if (!course.status.isEditable) throw const PermissionFailure();
    replace(course.id, sections: change(course));
  }

  void _editSection(
    String id,
    List<ManagedSection> Function(ManagedSection section) change,
  ) => _edit(
    (course) => course.sections.any((section) => section.id == id),
    (course) => [
      for (final section in course.sections)
        if (section.id == id) ...change(section) else section,
    ],
  );

  void _editLesson(
    String id,
    List<ManagedLesson> Function(ManagedLesson lesson) change,
  ) => _edit(
    (course) => course.lesson(id) != null,
    (course) => [
      for (final section in course.sections)
        ManagedSection(
          id: section.id,
          title: section.title,
          lessons: [
            for (final lesson in section.lessons)
              if (lesson.id == id) ...change(lesson) else lesson,
          ],
        ),
    ],
  );

  @override
  Future<List<OwnCourse>> fetchOwn(
    String userId, {
    required int offset,
    required int limit,
  }) async {
    _maybeFail();
    return [
      for (final course
          in courses.values
              .where((course) => course.creatorId == userId)
              .skip(offset)
              .take(limit))
        OwnCourse(
          id: course.id,
          title: course.details.title,
          isArabic: course.isArabic,
          status: course.status,
          rejectionReason: course.rejectionReason,
          opensAt: course.details.opensAt,
          closesAt: course.closesAt,
        ),
    ];
  }

  @override
  Future<ManagedCourse?> fetchCourse(String id) async {
    _maybeFail();
    if (nextFetchFailure case final failure?) {
      nextFetchFailure = null;
      throw failure;
    }
    return courses[id];
  }

  @override
  Future<String> createCourse(CourseDetails details) async {
    _maybeFail();
    final id = _newId('course');
    courses[id] = ManagedCourse(
      id: id,
      creatorId: 'member-id',
      creatorNickname: 'member',
      details: details,
      status: CourseStatus.draft,
      rejectionReason: null,
      submittedAt: null,
      sections: const [],
    );
    return id;
  }

  @override
  Future<void> updateCourse(String id, CourseDetails details) async {
    _maybeFail();
    replace(id, details: details);
  }

  @override
  Future<void> deleteCourse(String id) async {
    _maybeFail();
    courses.remove(id);
  }

  @override
  Future<void> saveGroup(String courseId, String? link) async {
    _maybeFail();
    if (!courses[courseId]!.status.isEditable) throw const PermissionFailure();
    replace(courseId, group: (link: link));
  }

  @override
  Future<void> addSection(String courseId, String title) async => _edit(
    (course) => course.id == courseId,
    (course) => [
      ...course.sections,
      ManagedSection(id: _newId('section'), title: title, lessons: const []),
    ],
  );

  @override
  Future<void> renameSection(String id, String title) async => _editSection(
    id,
    (section) => [
      ManagedSection(id: id, title: title, lessons: section.lessons),
    ],
  );

  @override
  Future<void> deleteSection(String id) async =>
      _editSection(id, (_) => const []);

  @override
  Future<void> reorderSections(String courseId, List<String> ids) async =>
      _edit(
        (course) => course.id == courseId,
        (course) => [
          for (final id in ids)
            course.sections.firstWhere((section) => section.id == id),
        ],
      );

  @override
  Future<String> addLesson(String sectionId, LessonDetails details) async {
    final id = _newId('lesson');
    _editSection(
      sectionId,
      (section) => [
        ManagedSection(
          id: section.id,
          title: section.title,
          lessons: [
            ...section.lessons,
            ManagedLesson(id: id, details: details, quiz: const []),
          ],
        ),
      ],
    );
    return id;
  }

  @override
  Future<void> updateLesson(String id, LessonDetails details) async =>
      _editLesson(
        id,
        (lesson) => [
          ManagedLesson(
            id: id,
            details: details,
            quiz: lesson.quiz,
            files: lesson.files,
          ),
        ],
      );

  @override
  Future<void> deleteLesson(String id) async =>
      _editLesson(id, (_) => const []);

  @override
  Future<void> reorderLessons(String sectionId, List<String> ids) async =>
      _editSection(
        sectionId,
        (section) => [
          ManagedSection(
            id: section.id,
            title: section.title,
            lessons: [
              for (final id in ids)
                section.lessons.firstWhere((lesson) => lesson.id == id),
            ],
          ),
        ],
      );

  @override
  Future<void> saveQuiz(String lessonId, List<QuestionDraft> questions) async =>
      _editLesson(
        lessonId,
        (lesson) => [
          ManagedLesson(
            id: lessonId,
            details: lesson.details,
            quiz: questions,
            files: lesson.files,
          ),
        ],
      );

  @override
  Future<void> addFile(
    String lessonId, {
    required bool isBook,
    required String title,
    bool isAudio = false,
    String? driveId,
    String? path,
  }) async => _editLesson(
    lessonId,
    (lesson) => [
      ManagedLesson(
        id: lessonId,
        details: lesson.details,
        quiz: lesson.quiz,
        files: [
          ...lesson.files,
          CourseFile(
            id: _newId('file'),
            title: title,
            isBook: isBook,
            isAudio: isAudio,
            driveId: driveId,
            path: path,
          ),
        ],
      ),
    ],
  );

  @override
  Future<void> deleteFile(CourseFile file) async => _editLesson(
    courses.values
        .expand((course) => course.sections)
        .expand((section) => section.lessons)
        .firstWhere((lesson) => lesson.files.contains(file))
        .id,
    (lesson) => [
      ManagedLesson(
        id: lesson.id,
        details: lesson.details,
        quiz: lesson.quiz,
        files: [
          for (final other in lesson.files)
            if (other.id != file.id) other,
        ],
      ),
    ],
  );

  @override
  Future<void> saveIntro(String courseId, CourseIntro intro) async {
    _maybeFail();
    if (!courses[courseId]!.status.isEditable) throw const PermissionFailure();
    replace(courseId, intro: intro);
  }

  @override
  Future<void> saveEntranceExam(
    String courseId,
    List<QuestionDraft> questions,
  ) async {
    _maybeFail();
    if (!courses[courseId]!.status.isEditable) throw const PermissionFailure();
    replace(courseId, entranceExam: questions);
  }

  /// Whether the user's courses go live at once.
  bool trusted = false;

  @override
  Future<List<CourseProblem>> submit(String courseId) async {
    _maybeFail();
    final sections = courses[courseId]!.sections;
    if (sections.isEmpty) return [CourseProblem.noSections];
    if (sections.any((section) => section.lessons.isEmpty)) {
      return [CourseProblem.emptySection];
    }
    if (sections
        .expand((section) => section.lessons)
        .any((lesson) => lesson.isQuiz && lesson.quiz.isEmpty)) {
      return [CourseProblem.emptyQuiz];
    }
    if (sections
        .expand((section) => section.lessons)
        .any((lesson) => lesson.details.isBook && lesson.book == null)) {
      return [CourseProblem.emptyBook];
    }
    if (_isPast(courses[courseId]!.details.closesAt)) {
      return [CourseProblem.closingPassed];
    }
    replace(
      courseId,
      status: trusted ? CourseStatus.published : CourseStatus.pendingReview,
    );
    return [];
  }

  @override
  Future<void> returnToDraft(String courseId) async {
    _maybeFail();
    replace(courseId, status: CourseStatus.draft);
  }

  @override
  Future<void> openAgain(
    String courseId, {
    int? days,
    DateTime? closesAt,
  }) async {
    _maybeFail();
    if (!courses[courseId]!.isClosed) throw const PermissionFailure();
    replace(
      courseId,
      closesAt:
          closesAt ??
          (days == null ? null : DateTime.now().add(Duration(days: days))),
    );
  }
}

bool _isPast(DateTime? time) => time != null && !time.isAfter(DateTime.now());

class FakeCertificateRepository implements CertificateRepository {
  FakeCertificateRepository(this._creator);

  final FakeCreatorRepository _creator;

  /// All of these are by course ID.
  final progress = <String, CertificateProgress>{};
  final designs = <String, CertificateDesign>{};
  final certificates = <String, Certificate>{};
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<CertificateProgress?> fetchProgress(String courseId) async =>
      progress[courseId];

  @override
  Future<void> claim(String courseId, String name) async {
    _maybeFail();
    certificates[courseId] ??= Certificate(
      design: designs[courseId]!,
      text: (
        name: name,
        courseTitle: 'title of $courseId',
        creatorNickname: 'badr',
        isArabic: false,
        date: DateTime(2026, 12, 28),
      ),
      code: 'ABCDEF012345',
    );
  }

  @override
  Future<CheckedCertificate?> check(String code) async {
    _maybeFail();
    final plain = code.replaceAll(RegExp('[ -]'), '').toUpperCase();
    return certificates.values
        .where((certificate) => certificate.code == plain)
        .firstOrNull
        ?.text;
  }

  @override
  Future<Certificate?> fetch(String courseId) async => certificates[courseId];

  @override
  Future<List<CertificateSummary>> fetchOwn({
    required int offset,
    required int limit,
  }) async => [
    for (final MapEntry(:key, :value)
        in certificates.entries.skip(offset).take(limit))
      CertificateSummary(
        courseId: key,
        courseTitle: value.text.courseTitle,
        isArabic: value.text.isArabic,
        date: value.text.date,
      ),
  ];

  @override
  Future<CertificateDesign?> fetchDesign(String courseId) async =>
      designs[courseId];

  @override
  Future<void> saveDesign(String courseId, CertificateDesign? design) async {
    _maybeFail();
    if (design == null) {
      designs.remove(courseId);
    } else {
      designs[courseId] = design;
    }
    _creator.replace(courseId, hasCertificate: design != null);
  }
}

class FakeModerationRepository implements ModerationRepository {
  FakeModerationRepository(this._creator, this._courses, this._profiles);

  final FakeProfileRepository _profiles;

  final FakeCreatorRepository _creator;
  final FakeCourseRepository _courses;
  final reports = <Report>[];
  bool admin = false;
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<void> report(
    String courseId,
    ReportReason reason,
    String details,
  ) async {
    _maybeFail();
    if (reports.any((report) => report.courseId == courseId)) {
      throw const ValidationFailure(ValidationReason.alreadyReported);
    }
    reports.add(
      Report(
        id: 'report-$courseId',
        courseId: courseId,
        courseTitle: courseId,
        isArabic: false,
        reason: reason,
        details: details,
      ),
    );
  }

  @override
  Future<void> block(String creatorId) async {
    _maybeFail();
    _courses.blocked.add(creatorId);
  }

  @override
  Future<void> unblock(String creatorId) async {
    _maybeFail();
    _courses.blocked.remove(creatorId);
  }

  @override
  Future<List<BlockedCreator>> fetchBlocked({
    required int offset,
    required int limit,
  }) async => [
    for (final id in _courses.blocked.skip(offset).take(limit))
      BlockedCreator(id: id, nickname: 'nickname of $id'),
  ];

  @override
  Future<bool> isAdmin() async {
    _maybeFail();
    return admin;
  }

  @override
  Future<bool> isTrusted() async => _creator.trusted;

  /// The IDs of trusted people.
  final trusted = <String>[];

  @override
  Future<List<TrustedAccount>> fetchTrusted({
    required int offset,
    required int limit,
  }) async => [
    for (final id in trusted.skip(offset).take(limit))
      TrustedAccount(id: id, nickname: _profiles.nicknames[id]!),
  ];

  void _setBadge(String id, AccountBadge? badge) =>
      _profiles.cards[id] = CreatorCard(
        picture: _profiles.cards[id]?.picture,
        learnerCount: _profiles.cards[id]?.learnerCount ?? 0,
        badge: badge,
      );

  @override
  Future<void> trust(String nickname) async {
    _maybeFail();
    final id = _profiles.nicknames.entries
        .where((entry) => entry.value == nickname)
        .firstOrNull
        ?.key;
    if (id == null) {
      throw const ValidationFailure(ValidationReason.accountNotFound);
    }
    trusted.add(id);
    _setBadge(id, AccountBadge.trusted);
  }

  @override
  Future<void> stopTrusting(String userId) async {
    _maybeFail();
    trusted.remove(userId);
    _setBadge(userId, null);
  }

  @override
  Future<List<PendingCourse>> fetchQueue({
    required int offset,
    required int limit,
  }) async => [
    for (final course
        in _creator.courses.values
            .where((course) => course.status == CourseStatus.pendingReview)
            .skip(offset)
            .take(limit))
      PendingCourse(
        id: course.id,
        title: course.details.title,
        isArabic: course.isArabic,
        creatorNickname: course.creatorNickname,
      ),
  ];

  @override
  Future<List<Report>> fetchReports({
    required int offset,
    required int limit,
  }) async => reports.skip(offset).take(limit).toList();

  void _checkSubmission(String courseId, String submittedAt) {
    final course = _creator.courses[courseId]!;
    if (course.status != CourseStatus.pendingReview ||
        course.submittedAt != submittedAt) {
      throw const ValidationFailure(ValidationReason.courseChanged);
    }
  }

  @override
  Future<void> approve(String courseId, {required String submittedAt}) async {
    _maybeFail();
    _checkSubmission(courseId, submittedAt);
    final details = _creator.courses[courseId]!.details;
    if (_isPast(details.closesAt)) {
      throw const ValidationFailure(ValidationReason.closingPassed);
    }
    final days = details.openDays;
    _creator.replace(
      courseId,
      status: CourseStatus.published,
      closesAt:
          details.closesAt ??
          (days == null
              ? null
              : (details.opensAt ?? DateTime.now()).add(Duration(days: days))),
    );
  }

  @override
  Future<List<PendingApplication>> fetchApplications({
    required int offset,
    required int limit,
  }) async {
    _maybeFail();
    return [
      for (final application
          in _creator.applications.values
              .where((a) => a.status == ApplicationStatus.pending)
              .skip(offset)
              .take(limit))
        PendingApplication(
          nickname: 'nickname of ${application.userId}',
          application: application,
        ),
    ];
  }

  @override
  Future<void> decideApplication(
    CreatorApplication application, {
    String? refusal,
  }) async {
    _maybeFail();
    final current = _creator.applications[application.userId]!;
    if (current.status != ApplicationStatus.pending ||
        current.submittedAt != application.submittedAt) {
      throw const ValidationFailure(ValidationReason.applicationChanged);
    }
    _creator.decide(
      application.userId,
      refusal == null ? ApplicationStatus.approved : ApplicationStatus.rejected,
      reason: refusal,
    );
  }

  @override
  Future<void> reject(
    String courseId, {
    required String submittedAt,
    required String reason,
  }) async {
    _maybeFail();
    _checkSubmission(courseId, submittedAt);
    _creator.replace(
      courseId,
      status: CourseStatus.rejected,
      rejectionReason: reason,
    );
  }

  @override
  Future<void> remove(String courseId, String reason) async {
    _maybeFail();
    _creator.replace(
      courseId,
      status: CourseStatus.rejected,
      rejectionReason: reason,
    );
    reports.removeWhere((report) => report.courseId == courseId);
  }

  /// Reviews removed by an admin, as 'courseId/userId'.
  final removedReviews = <String>[];

  @override
  Future<void> removeReview(String courseId, String userId) async {
    _maybeFail();
    removedReviews.add('$courseId/$userId');
    reports.removeWhere(
      (report) => report.courseId == courseId && report.reviewUserId == userId,
    );
  }

  @override
  Future<void> dismissReport(String id) async {
    _maybeFail();
    reports.removeWhere((report) => report.id == id);
  }

  @override
  Future<void> removePicture(String userId) async {
    _maybeFail();
    _profiles.setPicture(userId, null);
  }

  @override
  Future<void> clearProfile(String userId) async {
    _maybeFail();
    _profiles.details.remove(userId);
    _profiles.setPicture(userId, null);
    reports.removeWhere((report) => report.profileUserId == userId);
  }

  @override
  Future<String?> fetchCreatorEmail(String creatorId) async =>
      '$creatorId@example.com';
}

class FakeCoursePlanRepository implements CoursePlanRepository {
  FakeCoursePlanRepository(this._creator);

  final FakeCreatorRepository _creator;

  /// What the AI answers.
  CoursePlan? answer;
  AppFailure? nextFailure;

  /// Used instead of [answer] when there are any, one after the other.
  final answers = <ChatAnswer>[];
  final asked = <PlanLinks>[];
  final askedMessages = <List<ChatMessage>>[];
  final askedPlans = <CoursePlan?>[];
  final askedLeftOut = <List<String>>[];
  final saved = <CoursePlan>[];

  /// What the AI drafts, by video.
  var quizzes = <String, List<QuestionDraft>>{};
  var textQuiz = <QuestionDraft>[];
  final quizGroups = <List<String>>[];
  final askedQuizzes = <(int, String)>[];
  final texts = <String>[];
  AppFailure? nextQuizFailure;
  final reports = <String>[];

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<ChatAnswer> chat(
    List<ChatMessage> messages, {
    required PlanLinks links,
    required bool isAppArabic,
    CoursePlan? plan,
    List<String> leftOutIds = const [],
  }) async {
    asked.add(links);
    askedMessages.add(messages);
    askedPlans.add(plan);
    askedLeftOut.add(leftOutIds);
    // Long enough for a test to see the waiting text.
    await Future<void>.delayed(const Duration(seconds: 1));
    _maybeFail();
    return answers.isEmpty
        ? ChatAnswer(reply: 'Here is your course', plan: answer)
        : answers.removeAt(0);
  }

  void _maybeFailQuiz() {
    if (nextQuizFailure case final failure?) {
      nextQuizFailure = null;
      throw failure;
    }
  }

  @override
  Future<Map<String, List<QuestionDraft>>> draftQuizzes(
    List<String> videoIds, {
    required bool isArabic,
    int questions = CoursePlan.usualQuestions,
    String instructions = '',
  }) async {
    askedQuizzes.add((questions, instructions));
    quizGroups.add(videoIds);
    _maybeFailQuiz();
    return {for (final id in videoIds) id: quizzes[id] ?? const []};
  }

  @override
  Future<List<QuestionDraft>> draftQuizFromText({
    required String title,
    required String text,
    required bool isArabic,
  }) async {
    texts.add(text);
    _maybeFailQuiz();
    return textQuiz;
  }

  @override
  Future<String> save(CoursePlan plan) async {
    _maybeFail();
    saved.add(plan);
    return _creator.createCourse(
      CourseDetails(
        title: plan.title,
        description: plan.description,
        isArabic: plan.isArabic,
        minutes: plan.minutes,
      ),
    );
  }

  @override
  Future<void> report(String suggestion, String details) async {
    _maybeFail();
    reports.add('$details | $suggestion');
  }
}

class FakeHelpRepository implements HelpRepository {
  /// What the assistant answers. Null when it does not know.
  String? answer = 'Tap Home.';
  AppFailure? nextFailure;
  final asked = <String>[];
  final reports = <String>[];

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<String?> ask(String question) async {
    asked.add(question);
    _maybeFail();
    return answer;
  }

  @override
  Future<void> report({
    required String question,
    required String answer,
    required String details,
  }) async {
    _maybeFail();
    reports.add('$details|$question|$answer');
  }
}

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository(this._auth, this._profiles);

  final FakeAuthRepository _auth;
  final FakeProfileRepository _profiles;

  /// Reviews by course ID, the newest first.
  final reviews = <String, List<CourseReview>>{};

  /// The average and count the server would show, by course ID.
  final ratings = <String, (double, int)>{};
  final reported = <String>[];
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<CourseReviews> fetchReviews(String courseId) async {
    _maybeFail();
    final rating = ratings[courseId];
    return CourseReviews(
      reviews: [...?reviews[courseId]],
      average: rating?.$1,
      count: rating?.$2 ?? 0,
    );
  }

  @override
  Future<void> save(
    String courseId, {
    required int stars,
    required String body,
  }) async {
    _maybeFail();
    if (body.contains('http') || body.contains('@')) {
      throw const ValidationFailure(ValidationReason.reviewInvalid);
    }
    final userId = _auth.currentStatus.userId!;
    final list = reviews.putIfAbsent(courseId, () => [])
      ..removeWhere((review) => review.authorId == userId);
    list.insert(
      0,
      CourseReview(
        authorId: userId,
        nickname: _profiles.nicknames[userId] ?? '',
        stars: stars,
        body: body.trim(),
      ),
    );
  }

  @override
  Future<void> deleteMine(String courseId) async {
    _maybeFail();
    final userId = _auth.currentStatus.userId;
    reviews[courseId]?.removeWhere((review) => review.authorId == userId);
  }

  @override
  Future<void> report(String courseId, String authorId) async {
    _maybeFail();
    reported.add('$courseId/$authorId');
  }
}

class FakeFeedbackRepository implements FeedbackRepository {
  final open = <AppFeedback>[];
  AppFailure? nextFailure;

  void _maybeFail() {
    if (nextFailure case final failure?) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<void> send(FeedbackKind kind, String body) async {
    _maybeFail();
    open.add(
      AppFeedback(
        id: 'feedback-${open.length}',
        kind: kind,
        body: body.trim(),
        sentAt: DateTime(2027),
      ),
    );
  }

  @override
  Future<List<AppFeedback>> fetchOpen({
    required int offset,
    required int limit,
  }) async {
    _maybeFail();
    return open.skip(offset).take(limit).toList();
  }

  @override
  Future<void> finish(String id) async {
    _maybeFail();
    open.removeWhere((item) => item.id == id);
  }
}

class FakeStudyRepository implements StudyRepository {
  Streak streak = (days: 0, isToday: false);
  final mistakes = <Mistake>[];

  /// The right choice by question ID.
  final right = <String, String>{};
  final notes = <String, LessonNote>{};
  final due = <DueItem>[];

  /// Makes everything fail, until it is set back to null.
  AppFailure? failure;

  void _maybeFail() {
    if (failure case final failure?) throw failure;
  }

  @override
  Future<Streak> fetchStreak() async {
    _maybeFail();
    return streak;
  }

  @override
  Future<List<Mistake>> fetchMistakes() async {
    _maybeFail();
    return [...mistakes];
  }

  @override
  Future<bool> practise(String questionId, String choiceId) async {
    _maybeFail();
    final isRight = right[questionId] == choiceId;
    if (isRight) {
      mistakes.removeWhere((mistake) => mistake.question.id == questionId);
    }
    return isRight;
  }

  @override
  Future<String?> fetchNote(String lessonId) async {
    _maybeFail();
    return notes[lessonId]?.body;
  }

  @override
  Future<void> saveNote(String lessonId, String body) async {
    _maybeFail();
    if (body.trim().isEmpty) {
      notes.remove(lessonId);
    } else {
      notes[lessonId] = LessonNote(
        lessonId: lessonId,
        body: body.trim(),
        lessonTitle: 'title of $lessonId',
        courseId: 'course1',
        courseTitle: 'title of course1',
      );
    }
  }

  @override
  Future<List<LessonNote>> fetchNotes({
    required int offset,
    required int limit,
  }) async {
    _maybeFail();
    return notes.values.skip(offset).take(limit).toList();
  }

  @override
  Future<List<DueItem>> fetchDue() async {
    _maybeFail();
    return [...due];
  }
}

class FakeReminderScheduler implements ReminderScheduler {
  var isAllowed = true;

  /// Null until something was scheduled or cancelled.
  List<Reminder>? reminders;

  @override
  Future<bool> askPermission() async => isAllowed;

  @override
  Future<void> replaceAll(
    List<Reminder> reminders, {
    required String channel,
  }) async => this.reminders = reminders;
}
