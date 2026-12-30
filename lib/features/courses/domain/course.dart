import '../../../core/files/course_file.dart';
import '../../../core/files/reading_time.dart';
import '../../../core/widgets/account_badge.dart';
import 'course_intro.dart';

/// What Home shows: the searched words, and the language and time of a course.
typedef CourseFilter = ({String query, bool? isArabic, CourseLength? length});

/// How long a course takes, from [minMinutes] to just under [maxMinutes].
enum CourseLength {
  underOneHour(null, 60),
  oneToThreeHours(60, 180),
  threeToTenHours(180, 600),
  overTenHours(600, null);

  const CourseLength(this.minMinutes, this.maxMinutes);

  final int? minMinutes;
  final int? maxMinutes;

  bool fits(int minutes) =>
      minutes >= (minMinutes ?? 0) &&
      (maxMinutes == null || minutes < maxMinutes!);
}

/// A published course as listed on Home.
class CourseSummary {
  const CourseSummary({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.creatorNickname,
    required this.lessonCount,
    required this.coverVideoId,
    this.quizCount = 0,
    this.opensAt,
    this.closesAt,
    this.minutes,
    this.creatorBadge,
  });

  final String id;
  final String title;

  /// The language of the course, which can differ from the app language.
  final bool isArabic;
  final String creatorNickname;
  final AccountBadge? creatorBadge;
  final int lessonCount;

  /// Separate quizzes, not those below a video.
  final int quizCount;

  /// The trailer, or else the first lesson. Null when there is no video.
  final String? coverVideoId;

  /// Null when the course is open.
  final DateTime? opensAt;

  /// Null when the course stays open.
  final DateTime? closesAt;

  /// How long the course takes. Null when the creator did not say.
  final int? minutes;
}

/// A course the user has started, as listed in My Learning.
class StartedCourse {
  const StartedCourse({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.coverVideoId,
    required this.lessonCount,
    required this.completedCount,
    this.opensAt,
    this.closesAt,
    this.isClosed = false,
  });

  final String id;

  /// Null when the course is no longer published.
  final String? title;
  final bool isArabic;
  final String? coverVideoId;

  /// Lessons and separate quizzes.
  final int lessonCount;
  final int completedCount;

  /// Null when the course is open.
  final DateTime? opensAt;
  final DateTime? closesAt;

  /// The time of a limited course is over.
  final bool isClosed;
}

/// A course with all its lessons.
class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.isArabic,
    required this.creatorId,
    required this.creatorNickname,
    required this.sections,
    this.trailerVideoId,
    this.opensAt,
    this.closesAt,
    this.minutes,
    this.hasGroup = false,
    this.groupLink,
    this.hasEntranceExam = false,
    this.hasEntered = false,
    this.hiddenCount = 0,
    this.intro,
  });

  final String id;
  final String title;
  final String description;
  final bool isArabic;
  final String creatorId;
  final String creatorNickname;
  final List<Section> sections;
  final String? trailerVideoId;

  /// Null when the course is open. Until then its sections have no lessons.
  final DateTime? opensAt;
  final DateTime? closesAt;
  final int? minutes;

  /// The creator runs a group on WhatsApp or Telegram.
  final bool hasGroup;

  /// Null for guests, even when there is a group.
  final String? groupLink;

  /// Learners must pass an exam before the lessons open.
  final bool hasEntranceExam;

  /// The user passed the entrance exam.
  final bool hasEntered;

  /// Items that appear after passing the quiz of [gate].
  final int hiddenCount;

  /// What makes its page special. Null when the creator added nothing.
  final CourseIntro? intro;

  /// Until the exam is passed its sections have no lessons.
  bool get needsEntranceExam => hasEntranceExam && !hasEntered;

  List<Lesson> get lessons => [
    for (final section in sections) ...section.lessons,
  ];

  bool get isStarted => lessons.any((lesson) => lesson.progress.isStarted);

  /// Whose quiz must be passed before the rest appears. The server sends
  /// nothing after it, so it is the last one.
  Lesson? get gate => hiddenCount == 0 ? null : lessons.lastOrNull;

  /// The first lesson that is not complete, or null when all are. A lesson can
  /// be complete without its quiz, if the quiz was added later.
  Lesson? get nextLesson =>
      lessons.where((lesson) => !lesson.progress.isCompleted).firstOrNull ??
      gate;

  Lesson? lesson(String id) =>
      lessons.where((lesson) => lesson.id == id).firstOrNull;

  Lesson? lessonAfter(String id) =>
      lessons.skipWhile((lesson) => lesson.id != id).skip(1).firstOrNull;

  /// Replaces progress with newer values, by lesson ID.
  Course withProgress(Map<String, LessonProgress> newer) => Course(
    id: id,
    title: title,
    description: description,
    isArabic: isArabic,
    creatorId: creatorId,
    creatorNickname: creatorNickname,
    trailerVideoId: trailerVideoId,
    opensAt: opensAt,
    closesAt: closesAt,
    minutes: minutes,
    hasGroup: hasGroup,
    groupLink: groupLink,
    hasEntranceExam: hasEntranceExam,
    hasEntered: hasEntered,
    hiddenCount: hiddenCount,
    intro: intro,
    sections: [
      for (final section in sections)
        Section(
          title: section.title,
          lessons: [
            for (final lesson in section.lessons)
              lesson.withProgress(newer[lesson.id] ?? lesson.progress),
          ],
        ),
    ],
  );
}

class Section {
  const Section({required this.title, required this.lessons});

  final String title;
  final List<Lesson> lessons;
}

/// A video or a book, with or without a quiz, or a quiz alone.
class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.videoId,
    this.isBook = false,
    this.isMedia = false,
    this.files = const [],
    this.dueAt,
    this.readingTime,
    this.progress = const LessonProgress(),
  });

  final String id;
  final String title;

  /// Null for a book, a separate quiz and a lesson with own files only.
  final String? videoId;
  final bool isBook;

  /// The creator's own video or sound, without YouTube.
  final bool isMedia;

  /// The book, or the recordings of a video.
  final List<CourseFile> files;

  /// When it should be finished. It stays open afterwards.
  final DateTime? dueAt;

  /// Only for a book.
  final ReadingTime? readingTime;
  final LessonProgress progress;

  bool get isQuiz => videoId == null && !isBook && !isMedia;

  CourseFile? get book => files.where((file) => file.isBook).firstOrNull;
  List<CourseFile> get recordings => [
    for (final file in files)
      if (!file.isBook) file,
  ];

  bool isLateAt(DateTime now) =>
      !progress.isCompleted && dueAt != null && !dueAt!.isAfter(now);

  Lesson withProgress(LessonProgress progress) => Lesson(
    id: id,
    title: title,
    videoId: videoId,
    isBook: isBook,
    isMedia: isMedia,
    files: files,
    dueAt: dueAt,
    readingTime: readingTime,
    progress: progress,
  );
}

/// What the server has recorded for one lesson.
class LessonProgress {
  const LessonProgress({
    this.watchedSeconds = 0,
    this.isStarted = false,
    this.isWatched = false,
    this.isCompleted = false,
    this.pagesRead = 0,
    this.pageCount,
    this.lastPage,
  });

  final int watchedSeconds;
  final bool isStarted;

  /// Different pages of a book.
  final int pagesRead;

  /// Null until the book was opened.
  final int? pageCount;

  /// Where the reader stopped.
  final int? lastPage;

  /// 90% of the video was played, or of the book was read.
  final bool isWatched;

  /// Watched, and the quiz, if any, is passed. Never undone.
  final bool isCompleted;

  /// The same progress after something else the server reported.
  LessonProgress updated({required bool isCompleted}) => LessonProgress(
    watchedSeconds: watchedSeconds,
    isStarted: true,
    isWatched: isWatched || isCompleted,
    isCompleted: this.isCompleted || isCompleted,
    pagesRead: pagesRead,
    pageCount: pageCount,
    lastPage: lastPage,
  );
}
